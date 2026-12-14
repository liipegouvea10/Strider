import Foundation
import WatchConnectivity
import CryptoKit
import Flutter

/// Receives queued files without depending on a live Flutter isolate.
final class StriderWatchBridge: NSObject, WCSessionDelegate {
  static let shared = StriderWatchBridge()
  private let io = DispatchQueue(label: "strider.watch.inbox")
  private var channel: FlutterMethodChannel?
  private var session: WCSession? { WCSession.isSupported() ? WCSession.default : nil }
  private var owner: String { UserDefaults.standard.string(forKey: "strider.watch.owner") ?? "" }
  private var inbox: URL {
    let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("StriderWatchInbox", isDirectory: true)
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
    var value = root; var options = URLResourceValues(); options.isExcludedFromBackup = true
    try? value.setResourceValues(options)
    return root
  }
  func activate() { session?.delegate = self; session?.activate() }
  func attach(_ messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "strider/watch", binaryMessenger: messenger); channel = c
    c.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "account":
        let requested = args["owner"] as? String ?? ""
        guard requested.isEmpty || UUID(uuidString: requested) != nil else { result(FlutterError(code: "identity", message: "Invalid account", details: nil)); return }
        UserDefaults.standard.set(requested, forKey: "strider.watch.owner")
        self.publishAccount(); result(nil)
      case "pending":
        guard let requested = args["owner"] as? String, requested == self.owner, UUID(uuidString: requested) != nil else { result([]); return }
        self.io.async {
          let files = (try? FileManager.default.contentsOfDirectory(at: self.inbox, includingPropertiesForKeys: nil)) ?? []
          let rows = files.filter { $0.lastPathComponent.hasPrefix(requested + "_") }.sorted { $0.lastPathComponent < $1.lastPathComponent }.prefix(100).compactMap { url -> [String: String]? in
            guard let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else { return nil }; return ["envelope": text]
          }
          DispatchQueue.main.async { result(rows) }
        }
      case "ack":
        guard let requested = args["owner"] as? String, requested == self.owner, UUID(uuidString: requested) != nil,
              let run = args["run_id"] as? String, UUID(uuidString: run) != nil, let digest = args["digest"] as? String else { result(FlutterError(code: "identity", message: "Invalid receipt", details: nil)); return }
        self.io.async {
          let url = self.inbox.appendingPathComponent(requested + "_" + run + ".json")
          do {
            let data = try Data(contentsOf: url)
            guard let envelope = try JSONSerialization.jsonObject(with: data) as? [String: Any], let raw = envelope["payload"] as? String, let payload = Data(base64Encoded: raw), Self.digest(payload) == digest else { throw WatchInboxError.invalid }
            guard let session = self.session, session.activationState == .activated else { throw WatchInboxError.unavailable }
            // WC owns a durable copy of the receipt before the phone removes its inbox copy.
            session.transferUserInfo(["watch_ack": true, "owner": requested, "run_id": run, "digest": digest])
            try FileManager.default.removeItem(at: url)
            DispatchQueue.main.async { result(nil) }
          } catch { DispatchQueue.main.async { result(FlutterError(code: "receipt", message: "Receipt retained for retry", details: nil)) } }
        }
      default: result(FlutterMethodNotImplemented)
      }
    }
  }
  private enum WatchInboxError: Error { case invalid, unavailable }
  static func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
  private func publishAccount() {
    guard let s = session, s.activationState == .activated, s.isPaired, s.isWatchAppInstalled else { return }
    try? s.updateApplicationContext(["owner": owner])
  }
  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) { publishAccount() }
  func sessionWatchStateDidChange(_ session: WCSession) { publishAccount() }
  func sessionDidBecomeInactive(_ session: WCSession) {}
  func sessionDidDeactivate(_ session: WCSession) { session.activate() }
  func session(_ session: WCSession, didReceive file: WCSessionFile) {
    // Copy synchronously: the WC temporary URL expires when this callback returns.
    io.sync {
      do {
        let size = try file.fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size > 0, size <= 6_000_000 else { return }
        let bytes = try Data(contentsOf: file.fileURL)
        guard let envelope = try JSONSerialization.jsonObject(with: bytes) as? [String: Any], let b64 = envelope["payload"] as? String, let payload = Data(base64Encoded: b64), payload.count <= 4_000_000,
              let run = try JSONSerialization.jsonObject(with: payload) as? [String: Any], (run["version"] as? Int) == 1,
              let who = run["owner"] as? String, UUID(uuidString: who) != nil, let id = run["run_id"] as? String, UUID(uuidString: id) != nil else { return }
        let target = inbox.appendingPathComponent(who + "_" + id + ".json")
        if FileManager.default.fileExists(atPath: target.path) { guard try Data(contentsOf: target) == bytes else { return } }
        else {
          guard ((try? FileManager.default.contentsOfDirectory(atPath: inbox.path).count) ?? 0) < 100 else { return }
          try bytes.write(to: target, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        DispatchQueue.main.async { [weak self] in self?.channel?.invokeMethod("pending", arguments: nil) }
      } catch { /* The watch retains its original until a server receipt arrives. */ }
    }
  }
}
