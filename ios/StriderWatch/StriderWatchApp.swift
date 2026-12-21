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

  private let green = Color(red: 32.0 / 255, green: 217.0 / 255, blue: 120.0 / 255)
  private let surface = Color(white: 24.0 / 255)
  private let background = Color(white: 8.0 / 255)

  private var distance: Double { manager.summary?.distance_m ?? manager.run?.distance_m ?? 0 }
  private var elapsed: Double { manager.summary.map { $0.active_ms / 1000 } ?? manager.seconds }
  private var pace: String {
    guard distance > 5, elapsed > 0 else { return "—" }
    let seconds = Int((elapsed / (distance / 1000)).rounded())
    return String(format: "%d:%02d", seconds / 60, seconds % 60)
  }
  private var heart: String {
    if let run = manager.summary {
      guard !run.hr.isEmpty else { return "—" }
      return String(Int((run.hr.reduce(0) { $0 + $1.bpm } / Double(run.hr.count)).rounded()))
    }
    return manager.heart.map { String(Int($0.rounded())) } ?? "—"
  }
  private var energy: String {
    (manager.summary?.kcal ?? manager.run?.kcal).map { String(Int($0.rounded())) } ?? "—"
  }

  private var status: (title: String, icon: String, color: Color) {
    if manager.summary != nil { return ("Concluída", "checkmark.circle.fill", green) }
    if manager.run != nil && manager.paused { return ("Pausada", "pause.circle.fill", .yellow) }
    if manager.gpsReady {
      return (manager.run == nil ? "GPS pronto" : "Em corrida", "location.fill", green)
    }
    return ("Buscando GPS", "location", .secondary)
  }

  var body: some View {
    ScrollView {
      VStack(spacing: 9) {
        header
        if manager.run == nil && manager.summary == nil {
          readyView
        } else {
          metrics
          workoutActions
        }
        if voice.enabled && !voice.available {
          note("Instale a voz em português (Brasil) para ouvir o coach offline.")
        }
        if let message = manager.message { note(message) }
        if transfer.pending > 0 && manager.run == nil && manager.summary == nil {
          note("\(transfer.pending) treino(s) aguardando sincronização")
        }
      }
      .padding(.horizontal, 9)
      .padding(.bottom, 8)
    }
    .background(background.ignoresSafeArea())
    .scrollIndicators(.hidden)
    .toolbar(.hidden, for: .navigationBar)
    .onAppear { manager.prepare(); voice.refresh() }
    .onChange(of: phase) { _, next in if next == .active { manager.prepare() } }
    .confirmationDialog("Salvar corrida?", isPresented: $saveConfirmation, titleVisibility: .visible) {
      Button("Salvar corrida") { manager.save() }
      Button("Cancelar", role: .cancel) {}
    }
    .confirmationDialog("Descartar esta corrida?", isPresented: $discardConfirmation, titleVisibility: .visible) {
      Button("Descartar corrida", role: .destructive) { manager.discard() }
      Button("Cancelar", role: .cancel) {}
    }
  }

  private var header: some View {
    HStack(spacing: 5) {
      Image("StriderLogo")
        .resizable()
        .scaledToFit()
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
      Label(status.title, systemImage: status.icon)
        .font(typeface(11, relativeTo: .caption2))
        .foregroundStyle(status.color)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
      Spacer(minLength: 0)
      Button { voice.toggle() } label: {
        Image(systemName: voice.enabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(voice.enabled ? green : .secondary)
          .frame(width: 34, height: 32)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(voice.enabled ? "Silenciar coach de voz" : "Ativar coach de voz")
    }
  }

  private var readyView: some View {
    VStack(spacing: 9) {
      Image("StriderLogo")
        .resizable()
        .scaledToFit()
        .frame(width: 52, height: 52)
        .accessibilityHidden(true)
      Text("Corrida livre")
        .font(typeface(19, bold: true, relativeTo: .headline))
        .multilineTextAlignment(.center)
      actionButton("Iniciar", image: "play.fill", enabled: manager.gpsReady && !transfer.owner.isEmpty) {
        manager.start()
      }
      if transfer.owner.isEmpty {
        note("Abra o Strider no iPhone para vincular sua conta.")
      }
    }
  }

  private var metrics: some View {
    VStack(spacing: 7) {
      let km = (distance / 1000).formatted(.number.precision(.fractionLength(2)))
      VStack(spacing: 1) {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
          Text(km)
            .font(typeface(37, bold: true, relativeTo: .largeTitle))
            .monospacedDigit()
          Text("km")
            .font(typeface(13, relativeTo: .caption))
            .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        Text("Distância")
          .font(typeface(10, relativeTo: .caption2))
          .foregroundStyle(.secondary)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Distância: \(km) quilômetros")

      HStack(spacing: 5) {
        metric(pace, label: "Ritmo /km")
        metric(clock(elapsed), label: "Tempo")
      }
      HStack(spacing: 5) {
        metric(heart, label: manager.summary == nil ? "BPM" : "BPM médio", icon: "heart.fill", iconColor: .red)
        metric(energy, label: "kcal", icon: "flame.fill", iconColor: green)
      }
    }
  }

  @ViewBuilder
  private var workoutActions: some View {
    if manager.summary != nil {
      note(transfer.pending > 0 ? "Salva no relógio · \(transfer.pending) na fila" : "Corrida salva")
      actionButton("Concluir", image: "checkmark") { manager.next() }
    } else if manager.paused {
      HStack(spacing: 5) {
        actionButton("Retomar", image: "play.fill") { manager.resume() }
        actionButton("Encerrar", image: "stop.fill", secondary: true) { saveConfirmation = true }
      }
      Button("Descartar", systemImage: "trash") { discardConfirmation = true }
        .font(typeface(11, relativeTo: .caption2))
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityLabel("Descartar corrida")
    } else {
      actionButton("Pausar", image: "pause.fill") { manager.pause() }
    }
  }

  private func actionButton(
    _ title: String, image: String, enabled: Bool = true, secondary: Bool = false,
    action: @escaping () -> Void
  ) -> some View {
    Button {
      WKInterfaceDevice.current().play(.click)
      action()
    } label: {
      Label(title, systemImage: image)
        .font(typeface(12, bold: true, relativeTo: .caption))
        .foregroundStyle(secondary ? Color.white : background)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(secondary ? surface : green, in: RoundedRectangle(cornerRadius: 13))
    }
    .buttonStyle(.plain)
    .disabled(!enabled)
    .opacity(enabled ? 1 : 0.45)
  }

  private func metric(_ value: String, label: String, icon: String? = nil, iconColor: Color = .secondary) -> some View {
    VStack(spacing: 3) {
      HStack(spacing: 3) {
        if let icon {
          Image(systemName: icon)
            .font(.system(size: 9))
            .foregroundStyle(iconColor)
        }
        Text(value)
          .font(typeface(icon == nil ? 20 : 15, bold: true, relativeTo: .headline))
          .monospacedDigit()
      }
      .lineLimit(1)
      .minimumScaleFactor(0.65)
      Text(label)
        .font(typeface(9, relativeTo: .caption2))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
    .frame(maxWidth: .infinity)
    .padding(.horizontal, 4)
    .padding(.vertical, 5)
    .background(surface, in: RoundedRectangle(cornerRadius: 10))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
    .accessibilityValue(value)
  }

  private func note(_ text: String) -> some View {
    Text(text)
      .font(typeface(10, relativeTo: .caption2))
      .multilineTextAlignment(.center)
      .foregroundStyle(.secondary)
  }

  private func typeface(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle) -> Font {
    .custom(bold ? "StriderJakartaSans-Bold" : "StriderJakartaSans-SemiBold", size: size, relativeTo: style)
  }

  private func clock(_ value: Double) -> String {
    let seconds = max(0, Int(value))
    return seconds >= 3600
      ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
      : String(format: "%02d:%02d", seconds / 60, seconds % 60)
  }
}
