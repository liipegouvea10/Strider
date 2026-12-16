import ActivityKit
import SwiftUI
import WidgetKit

@available(iOSApplicationExtension 16.2, *)
struct RunClock: View {
    let state: StriderRunAttributes.ContentState

    var body: some View {
        Group {
            if state.paused {
                let hours = state.seconds / 3600
                let minutes = (state.seconds % 3600) / 60
                let seconds = state.seconds % 60
                Text(hours > 0
                     ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
                     : String(format: "%d:%02d", minutes, seconds))
            } else {
                Text(timerInterval: state.timerStart...Date.distantFuture, countsDown: false)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.center)
    }
}

@main
@available(iOSApplicationExtension 16.2, *)
struct StriderLiveActivity: Widget {
    private let accent = Color.white
    private let brandGreen = Color(red: 32.0 / 255, green: 217.0 / 255, blue: 120.0 / 255)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StriderRunAttributes.self) { context in
            VStack(spacing: 10) {
                HStack {
                    Text(context.state.paused ? "Corrida pausada" : "Corrida em andamento")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer()
                    logo(size: 29)
                }
                metrics(context.state)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .activityBackgroundTint(Color(white: 0.07))
            .activitySystemActionForegroundColor(accent)
            .widgetURL(URL(string: "strider://run"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    logo(size: 24)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.paused ? "Pausada" : "Strider")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accent)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    metrics(context.state)
                }
            } compactLeading: {
                RunClock(state: context.state)
                    .font(.caption2.weight(.bold))
                    .frame(width: 55)
                    .foregroundStyle(accent)
                    .accessibilityLabel("Tempo decorrido")
            } compactTrailing: {
                Text("\(distance(context.state)) km")
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
            } minimal: {
                logo(size: 17)
            }
            .widgetURL(URL(string: "strider://run"))
            .keylineTint(accent)
        }
    }

    private func metrics(_ state: StriderRunAttributes.ContentState) -> some View {
        HStack(alignment: .top, spacing: 8) {
            metric("Tempo") { RunClock(state: state) }
            metric("Pace médio (/km)", highlighted: true) { Text(state.pace ?? "—") }
            metric("Distância (km)") { Text(distance(state)) }
        }
    }

    private func metric<Value: View>(
        _ label: String,
        highlighted: Bool = false,
        @ViewBuilder value: () -> Value
    ) -> some View {
        VStack(spacing: 3) {
            value()
                .font(.system(size: highlighted ? 32 : 27, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .foregroundStyle(highlighted ? accent : .white.opacity(0.9))
                .frame(height: 38)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func logo(size: CGFloat) -> some View {
        Image("StriderLogo")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(brandGreen)
            .accessibilityLabel("Strider")
    }

    private func distance(_ state: StriderRunAttributes.ContentState) -> String {
        state.distanceKm.formatted(.number.precision(.fractionLength(2)))
    }
}
