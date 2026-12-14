import AVFoundation
import Combine
import Foundation

struct WatchCoachWords {
  static func time(_ total: Int) -> String {
    let value = max(0, total), m = value / 60, s = value % 60
    var parts: [String] = []
    if m > 0 { parts.append("\(m) \(m == 1 ? "minuto" : "minutos")") }
    if s > 0 || parts.isEmpty { parts.append("\(s) \(s == 1 ? "segundo" : "segundos")") }
    return parts.joined(separator: " e ")
  }
  static func kilometer(_ n: Int, km: Double, seconds: Int) -> String {
    "Quilômetro \(n) concluído. Tempo total: \(time(seconds)). Ritmo médio: \(time(Int((Double(seconds) / km).rounded()))) por quilômetro."
  }
  static func finish(km: Double, seconds: Int) -> String {
    "Corrida finalizada. Distância total de \(String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), km).replacingOccurrences(of: ".", with: ",")) \(km == 1 ? "quilômetro" : "quilômetros") em \(time(seconds))."
  }
}
final class WatchVoiceCoach: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
  static let shared = WatchVoiceCoach()
  @Published private(set) var enabled = UserDefaults.standard.object(forKey: "strider.coach.enabled") as? Bool ?? true
  @Published private(set) var available = false
  private let synth = AVSpeechSynthesizer()
  private let audio = AVAudioSession.sharedInstance()
  private var voice: AVSpeechSynthesisVoice?
  private var queue: [String] = []
  private var current: AVSpeechUtterance?
  private var generation = 0
  private var activation: UUID?
  private var deadline: DispatchWorkItem?
  private var interruption: NSObjectProtocol?
  override init() {
    super.init(); synth.delegate = self; synth.usesApplicationAudioSession = true; refresh()
    interruption = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: audio, queue: .main) { [weak self] n in
      guard let value = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, value == AVAudioSession.InterruptionType.began.rawValue else { return }
      self?.stop()
    }
  }
  func refresh() { voice = AVSpeechSynthesisVoice.speechVoices().first { $0.language.lowercased() == "pt-br" }; available = voice != nil }
  func toggle() { enabled.toggle(); UserDefaults.standard.set(enabled, forKey: "strider.coach.enabled"); if !enabled { stop() } else { refresh() } }
  func say(_ text: String, priority: Bool = false) {
    if priority { stop() }
    guard enabled, available else { return }; queue.append(text); pump()
  }
  private func pump() {
    guard current == nil, activation == nil, enabled, let voice = voice, !queue.isEmpty else { return }
    let text = queue.removeFirst(), token = generation, request = UUID(); activation = request
    let timeout = DispatchWorkItem { [weak self] in
      guard let self = self, self.activation == request else { return }; self.activation = nil; self.stop()
    }; deadline = timeout; DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: timeout)
    do {
      try audio.setCategory(.playback, mode: .voicePrompt, policy: .default, options: [.duckOthers, .mixWithOthers, .interruptSpokenAudioAndMixWithOthers])
      // watchOS authorizes routes asynchronously; never force a Bluetooth/speaker route.
      audio.activate(options: []) { [weak self] success, _ in
        DispatchQueue.main.async {
          guard let self = self else { return }
          guard self.activation == request else {
            if self.current == nil && self.activation == nil { self.release() }; return
          }
          self.activation = nil; self.deadline?.cancel(); self.deadline = nil
          guard token == self.generation, self.enabled, success else {
            self.release(); self.pump(); return
          }
          let u = AVSpeechUtterance(string: text); u.voice = voice; u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.96; u.volume = 1
          self.current = u; self.synth.speak(u)
          let item = DispatchWorkItem { [weak self] in self?.stop() }; self.deadline = item
          DispatchQueue.main.asyncAfter(deadline: .now() + 40, execute: item)
        }
      }
    } catch { activation = nil; deadline?.cancel(); deadline = nil; release(); queue.removeAll() }
  }
  func stop() {
    generation += 1; queue.removeAll(); current = nil
    if activation == nil { deadline?.cancel(); deadline = nil }
    synth.stopSpeaking(at: .immediate); release()
    // An in-flight activation owns its callback and then releases the old session.
  }
  private func release() { try? audio.setActive(false, options: .notifyOthersOnDeactivation) }
  private func finished(_ u: AVSpeechUtterance) {
    guard current === u else { return }; current = nil; deadline?.cancel(); deadline = nil; release(); pump()
  }
  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { DispatchQueue.main.async { self.finished(utterance) } }
  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) { DispatchQueue.main.async { self.finished(utterance) } }
  deinit { if let o = interruption { NotificationCenter.default.removeObserver(o) }; release() }
}
