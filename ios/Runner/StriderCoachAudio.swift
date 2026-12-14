import AVFoundation
import Flutter

/// Controls a brief spoken prompt, never a silent background audio loop.
final class StriderCoachAudio {
  private let channel: FlutterMethodChannel
  private let audio = AVAudioSession.sharedInstance()
  private var interruption: NSObjectProtocol?
  private var watchdog: DispatchWorkItem?
  init(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "strider/coach_audio", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(false); return }
      do {
        switch call.method {
        case "activate":
          try self.audio.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .mixWithOthers])
          try self.audio.setActive(true)
          self.watchdog?.cancel()
          let watchdog = DispatchWorkItem { [weak self] in self?.release(); self?.channel.invokeMethod("interrupted", arguments: nil) }
          self.watchdog = watchdog; DispatchQueue.main.asyncAfter(deadline: .now() + 45, execute: watchdog)
          result(true)
        case "deactivate": self.release(); result(nil)
        default: result(FlutterMethodNotImplemented)
        }
      } catch { self.release(); result(false) }
    }
    interruption = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: audio, queue: .main) { [weak self] n in
      guard let value = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, value == AVAudioSession.InterruptionType.began.rawValue else { return }
      self?.release(); self?.channel.invokeMethod("interrupted", arguments: nil)
    }
  }
  private func release() { watchdog?.cancel(); watchdog = nil; try? audio.setActive(false, options: .notifyOthersOnDeactivation) }
  deinit { if let o = interruption { NotificationCenter.default.removeObserver(o) }; release(); channel.setMethodCallHandler(nil) }
}
