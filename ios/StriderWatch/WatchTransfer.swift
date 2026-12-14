import Foundation
import CryptoKit
import Security
import WatchConnectivity
import Combine

struct WatchPoint: Codable {
  let lat: Double; let lng: Double; let t: Double; let acc: Double; let segment: Int; let alt: Double?
  let mocked: Bool
}
struct WatchSplit: Codable { let m: Double; let s: Double; let e: Double? }
struct HeartPoint: Codable { let t: Double; let bpm: Double }
struct WatchWorkout: Codable {
  var version = 1
  var owner: String; var device_id: String; var run_id = UUID().uuidString.lowercased()
  var platform = "watchos"
  var started_ms: Double; var ended_ms: Double = 0; var offset_minutes = 0
  var active_ms: Double = 0; var distance_m: Double = 0
  var intervals: [[Double]] = []; var route: [WatchPoint] = []; var hr: [HeartPoint] = []
  var kcal: Double? = nil
  var splits: [WatchSplit]? = nil
  var voice_km: Int? = nil
  // Explicitly encode null calories: never invent missing sensor measurements.
  enum CodingKeys: String, CodingKey { case version,owner,device_id,run_id,platform,started_ms,ended_ms,offset_minutes,active_ms,distance_m,intervals,route,hr,kcal,splits,voice_km }
  func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(version, forKey: .version); try c.encode(owner, forKey: .owner); try c.encode(device_id, forKey: .device_id); try c.encode(run_id, forKey: .run_id); try c.encode(platform, forKey: .platform)
    try c.encode(started_ms, forKey: .started_ms); try c.encode(ended_ms, forKey: .ended_ms); try c.encode(offset_minutes, forKey: .offset_minutes); try c.encode(active_ms, forKey: .active_ms); try c.encode(distance_m, forKey: .distance_m)
    try c.encode(intervals, forKey: .intervals); try c.encode(route, forKey: .route); try c.encode(hr, forKey: .hr)
    try c.encodeIfPresent(splits, forKey: .splits)
    try c.encodeIfPresent(voice_km, forKey: .voice_km)
    if let energy = kcal { try c.encode(energy, forKey: .kcal) } else { try c.encodeNil(forKey: .kcal) }
  }
}

/// Files are deleted only after a matching committed-server ACK, never just WC delivery.
final class WatchTransfer: NSObject, ObservableObject, WCSessionDelegate {
  static let shared = WatchTransfer()
  @Published private(set) var owner = UserDefaults.standard.string(forKey: "strider.owner") ?? ""
  @Published private(set) var pending = 0
  private(set) var contentObservation: NSKeyValueObservation?
  var backgroundFinished: (() -> Void)?
  private var session: WCSession? { WCSession.isSupported() ? WCSession.default : nil }
  var root: URL {
    let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("StriderWatch", isDirectory: true)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    var value = url; var options = URLResourceValues(); options.isExcludedFromBackup = true; try? value.setResourceValues(options)
    return url
  }
  var checkpoint: URL { root.appendingPathComponent("active.json") }
  private var queue: URL {
    let u = root.appendingPathComponent("outbox", isDirectory: true); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u
  }
  var device: String {
    if let id = UserDefaults.standard.string(forKey: "strider.device") { return id }
    let id = UUID().uuidString.lowercased(); UserDefaults.standard.set(id, forKey: "strider.device"); return id
  }
  override init() {
    super.init(); refreshCount()
    if let s = session {
      s.delegate = self
      contentObservation = s.observe(\.hasContentPending, options: [.new]) { [weak self] _, _ in DispatchQueue.main.async { self?.finishBackgroundIfReady() } }
      s.activate()
    }
  }
  private func files() -> [URL] { ((try? FileManager.default.contentsOfDirectory(at: queue, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "json" } }
  func isQueued(_ id: String) -> Bool { FileManager.default.fileExists(atPath: queue.appendingPathComponent(id + ".json").path) }
  private func refreshCount() { pending = files().count }
  private func key() throws -> P256.Signing.PrivateKey {
    let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "strider.watch.signing", kSecAttrAccount as String: "p256"]
    var item: CFTypeRef?; let status = SecItemCopyMatching(query.merging([kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]) { _, b in b } as CFDictionary, &item)
    if status == errSecSuccess, let data = item as? Data { return try P256.Signing.PrivateKey(rawRepresentation: data) }
    guard status == errSecItemNotFound else { throw TransferError.keyUnavailable }
    let k = P256.Signing.PrivateKey()
    let add = query.merging([kSecValueData as String: k.rawRepresentation, kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { _, b in b }
    guard SecItemAdd(add as CFDictionary, nil) == errSecSuccess else { throw TransferError.keyUnavailable }
    return k
  }
  enum TransferError: Error { case queueFull, tooLarge, keyUnavailable }
  func enqueue(_ run: WatchWorkout) throws {
    guard !isQueued(run.run_id) else { throw TransferError.queueFull }
    guard files().count < 100 else { throw TransferError.queueFull }
    let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
    let bytes = try encoder.encode(run); guard bytes.count <= 4_000_000 else { throw TransferError.tooLarge }
    let signingKey = try key()
    let envelope = ["payload": bytes.base64EncodedString(), "signature": try signingKey.signature(for: bytes).rawRepresentation.base64EncodedString(), "public_key": signingKey.publicKey.derRepresentation.base64EncodedString()]
    let data = try JSONSerialization.data(withJSONObject: envelope, options: [.sortedKeys])
    try data.write(to: queue.appendingPathComponent(run.run_id + ".json"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    refreshCount(); flush()
  }
  func refreshAccount() {
    guard let context = session?.receivedApplicationContext, let incoming = context["owner"] as? String,
          incoming.isEmpty || UUID(uuidString: incoming) != nil else { return }
    // A pending run always stays bound to the original authenticated owner.
    guard incoming == owner || (!FileManager.default.fileExists(atPath: checkpoint.path) && files().isEmpty) else { return }
    owner = incoming; UserDefaults.standard.set(incoming, forKey: "strider.owner")
  }
  func flush() {
    guard let s = session, s.activationState == .activated, s.isCompanionAppInstalled else { return }
    let outstanding = Set(s.outstandingFileTransfers.map { $0.file.fileURL.lastPathComponent })
    for u in files() where !outstanding.contains(u.lastPathComponent) { s.transferFile(u, metadata: ["strider_watch": 1]) }
  }
  func finishBackgroundIfReady() {
    if let s = session, s.activationState == .activated, !s.hasContentPending { backgroundFinished?(); backgroundFinished = nil }
  }
  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    DispatchQueue.main.async { self.refreshAccount(); self.flush(); self.finishBackgroundIfReady() }
  }
  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) { DispatchQueue.main.async { self.refreshAccount(); self.flush() } }
  func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) { DispatchQueue.main.async { self.finishBackgroundIfReady() } }
  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    DispatchQueue.main.async {
      defer { self.finishBackgroundIfReady() }
      guard userInfo["watch_ack"] as? Bool == true, let who = userInfo["owner"] as? String, UUID(uuidString: who) != nil, let id = userInfo["run_id"] as? String, UUID(uuidString: id) != nil, let digest = userInfo["digest"] as? String else { return }
      let url = self.queue.appendingPathComponent(id + ".json")
      guard let bytes = try? Data(contentsOf: url), let envelope = try? JSONSerialization.jsonObject(with: bytes) as? [String: String], let b64 = envelope["payload"], let payload = Data(base64Encoded: b64), let run = try? JSONDecoder().decode(WatchWorkout.self, from: payload), run.owner == who,
            SHA256.hash(data: payload).map({ String(format: "%02x", $0) }).joined() == digest else { return }
      try? FileManager.default.removeItem(at: url); self.refreshCount(); self.refreshAccount()
    }
  }
}
