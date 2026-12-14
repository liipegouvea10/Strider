import SwiftUI
import WatchKit

@main
struct StriderWatchApp: App {
  @WKApplicationDelegateAdaptor(WatchAppDelegate.self) var delegate
  var body: some Scene { WindowGroup { WatchRunView() } }
}
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
  private var background = Set<WKRefreshBackgroundTask>()
  func applicationDidFinishLaunching() { _ = WatchTransfer.shared; _ = WatchWorkoutManager.shared }
  func handleActiveWorkoutRecovery() { WatchWorkoutManager.shared.recover() }
  func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
    for task in backgroundTasks {
      if task is WKWatchConnectivityRefreshBackgroundTask { background.insert(task) }
      else { task.setTaskCompletedWithSnapshot(false) }
    }
    WatchTransfer.shared.backgroundFinished = { [weak self] in
      guard let self = self else { return }
      for task in self.background { task.setTaskCompletedWithSnapshot(false) }; self.background.removeAll()
    }
    WatchTransfer.shared.finishBackgroundIfReady()
  }
}
struct WatchRunView: View {
  @ObservedObject private var manager = WatchWorkoutManager.shared
  @ObservedObject private var voice = WatchVoiceCoach.shared
  @ObservedObject private var transfer = WatchTransfer.shared
  @Environment(\.scenePhase) private var phase
  @State private var saveConfirmation = false
  @State private var discardConfirmation = false
  private let accent = Color.white
  private var distance: Double { manager.summary?.distance_m ?? manager.run?.distance_m ?? 0 }
  private var elapsed: Double { manager.summary.map { $0.active_ms / 1000 } ?? manager.seconds }
  private var pace: String {
    guard distance > 5, elapsed > 0 else { return "—" }
    let s = Int((elapsed / (distance / 1000)).rounded()); return String(format: "%02d:%02d", s / 60, s % 60)
  }
  private var heart: String {
    if let r = manager.summary { return r.hr.isEmpty ? "—" : String(Int((r.hr.reduce(0) { $0 + $1.bpm } / Double(r.hr.count)).rounded())) }
    return manager.heart.map { String(Int($0.rounded())) } ?? "—"
  }
  private var energy: String { (manager.summary?.kcal ?? manager.run?.kcal).map { String(Int($0.rounded())) } ?? "—" }
  private func clock(_ value: Double) -> String { let s = max(0, Int(value)); return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%02d:%02d", s / 60, s % 60) }
  var body: some View {
    GeometryReader { proxy in
      ScrollView {
        VStack(spacing: 6) {
          HStack(spacing: 4) {
            Image(systemName: manager.paused && manager.run != nil ? "pause.fill" : "location.fill")
            Text(manager.summary != nil ? "CONCLUÍDA" : manager.run == nil ? (manager.gpsReady ? "GPS PRONTO" : "BUSCANDO GPS") : manager.paused ? "PAUSADA" : "GPS")
              .font(.custom("Rajdhani-Bold", size: 11)).lineLimit(1).minimumScaleFactor(0.7)
            Button { voice.toggle() } label: { Image(systemName: voice.enabled ? "speaker.wave.2.fill" : "speaker.slash.fill").font(.system(size: 12)) }
              .buttonStyle(.plain).accessibilityLabel(voice.enabled ? "Silenciar coach de voz" : "Ativar coach de voz")
            Spacer(minLength: 1)
            Image("StriderLogo").resizable().scaledToFit().frame(width: 19, height: 19)
            Text(Date(), style: .time).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
          }.foregroundStyle(manager.paused && manager.run != nil ? Color.gray : accent)
          if manager.run == nil && manager.summary == nil {
            Image("StriderLogo").resizable().scaledToFit().frame(width: 66, height: 66)
            icon("play.fill", color: accent, enabled: manager.gpsReady && !transfer.owner.isEmpty) { manager.start() }
            if transfer.owner.isEmpty { Text("Abra o Strider no iPhone para vincular sua conta.").font(.system(size: 11)).multilineTextAlignment(.center).foregroundStyle(.secondary) }
          } else {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
              Text(String(format: "%.2f", distance / 1000)).font(.custom("Rajdhani-Bold", size: min(62, proxy.size.width * 0.32))).minimumScaleFactor(0.6)
              Text("KM").font(.custom("Rajdhani-Bold", size: 19))
            }.lineLimit(1)
            HStack(spacing: 5) { metric(pace, label: "/KM"); metric(clock(elapsed), label: "TEMPO") }
            HStack(spacing: 7) {
              sensor("heart.fill", value: heart, label: manager.summary == nil ? "BPM" : "BPM MÉD.", color: .red)
              sensor("flame.fill", value: energy, label: "KCAL", color: accent)
            }
            if manager.summary != nil {
              Text("Salva no relógio · \(transfer.pending) na fila").font(.system(size: 10)).foregroundStyle(.secondary)
              icon("checkmark", color: accent) { manager.next() }
            } else if manager.paused {
              HStack(spacing: 10) {
                icon("play.fill", color: accent) { manager.resume() }
                icon("stop.fill", color: Color(red: 0.7, green: 0.12, blue: 0.23)) { saveConfirmation = true }
              }
              Button { discardConfirmation = true } label: { Image(systemName: "trash").font(.system(size: 12)) }.buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Descartar corrida")
            } else { icon("pause.fill", color: accent) { manager.pause() } }
          }
          if voice.enabled && !voice.available { Text("Instale a voz português (Brasil) para usar offline.").font(.system(size: 9)).foregroundStyle(.secondary).multilineTextAlignment(.center) }
          if let message = manager.message { Text(message).font(.system(size: 10)).multilineTextAlignment(.center).foregroundStyle(.secondary) }
          if transfer.pending > 0 && manager.run == nil && manager.summary == nil { Text("\(transfer.pending) treino(s) aguardando sincronização").font(.system(size: 10)).multilineTextAlignment(.center).foregroundStyle(.secondary) }
        }.padding(.horizontal, 9).padding(.bottom, 8)
      }.background(Color.black).scrollIndicators(.hidden)
    }.background(Color.black).toolbar(.hidden, for: .navigationBar)
      .onAppear { manager.prepare(); voice.refresh() }
      .onChange(of: phase) { _, next in if next == .active { manager.prepare() } }
      .confirmationDialog("Salvar corrida?", isPresented: $saveConfirmation, titleVisibility: .visible) {
        Button { manager.save() } label: { Image(systemName: "checkmark") }.accessibilityLabel("Salvar corrida")
        Button(role: .cancel) {} label: { Image(systemName: "xmark") }.accessibilityLabel("Cancelar")
      }
      .confirmationDialog("Descartar esta corrida?", isPresented: $discardConfirmation, titleVisibility: .visible) {
        Button(role: .destructive) { manager.discard() } label: { Image(systemName: "trash") }.accessibilityLabel("Descartar corrida")
        Button(role: .cancel) {} label: { Image(systemName: "xmark") }.accessibilityLabel("Cancelar")
      }
  }
  private func icon(_ name: String, color: Color, enabled: Bool = true, action: @escaping () -> Void) -> some View {
    Button { WKInterfaceDevice.current().play(.click); action() } label: {
      Image(systemName: name).font(.system(size: 24, weight: .bold)).foregroundStyle(name == "stop.fill" ? Color.white : Color.black)
        .frame(maxWidth: 88).frame(height: 43)
        .background(LinearGradient(colors: [color.opacity(0.95), color.opacity(0.52)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(color.opacity(0.85), lineWidth: 1.5)).shadow(color: color.opacity(0.22), radius: 5, y: 2)
    }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.4)
      .accessibilityLabel(name == "play.fill" ? (manager.run == nil ? "Iniciar corrida" : "Retomar corrida") : name == "pause.fill" ? "Pausar corrida" : name == "stop.fill" ? "Encerrar corrida" : "Concluir")
  }
  private func metric(_ value: String, label: String) -> some View {
    VStack(spacing: 0) { Text(value).font(.custom("Rajdhani-Bold", size: 25)).lineLimit(1).minimumScaleFactor(0.7); Text(label).font(.system(size: 10)).foregroundStyle(.secondary) }
      .frame(maxWidth: .infinity).padding(.vertical, 3).background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 9))
      .overlay(RoundedRectangle(cornerRadius: 9).stroke(accent.opacity(0.22)))
  }
  private func sensor(_ name: String, value: String, label: String, color: Color) -> some View {
    HStack(spacing: 2) { Image(systemName: name).foregroundStyle(color); Text(value).font(.custom("Rajdhani-Bold", size: 20)); Text(label).font(.system(size: 8)).foregroundStyle(.secondary) }.frame(maxWidth: .infinity).lineLimit(1).minimumScaleFactor(0.7)
  }
}
