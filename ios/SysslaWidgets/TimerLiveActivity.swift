import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct SysslaWidgets: WidgetBundle {
    var body: some Widget {
        TimerLiveActivity()
    }
}

struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerAttributes.self) { context in
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.name).font(.headline).lineLimit(1)
                    Text(context.state.start, style: .timer)
                        .font(.system(size: 44, weight: .bold)).monospacedDigit()
                        .foregroundStyle(Theme.accent)
                    TodayLabel(state: context.state)
                }
                Spacer(minLength: 0)
                StopButton(size: 68)
            }
            .padding(18)
            .foregroundStyle(Theme.text)
            .activityBackgroundTint(Theme.background)
            .activitySystemActionForegroundColor(Theme.text)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading) {
                        Text(context.state.name).font(.headline).lineLimit(1)
                        Text(context.state.start, style: .timer)
                            .font(.title.bold()).monospacedDigit()
                            .foregroundStyle(Theme.accent)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) { StopButton(size: 52) }
                DynamicIslandExpandedRegion(.bottom) { TodayLabel(state: context.state) }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(Theme.accent)
            } compactTrailing: {
                Text(context.state.start, style: .timer)
                    .monospacedDigit().multilineTextAlignment(.trailing)
                    .frame(maxWidth: 60)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(Theme.accent)
            }
            .keylineTint(Theme.orange)
        }
    }
}

private struct TodayLabel: View {
    let state: TimerAttributes.ContentState

    var body: some View {
        Group {
            if let start = state.todayStart {
                Text("Today \(Text(start, style: .timer))")
            } else {
                Text("Started \(Text(state.start, format: .dateTime.weekday().hour().minute()))")
            }
        }
        .font(.subheadline).monospacedDigit().foregroundStyle(Theme.secondary)
    }
}

private struct StopButton: View {
    let size: CGFloat

    var body: some View {
        Button(intent: StopTimerIntent()) {
            Image(systemName: "stop.fill")
                .font(.system(size: size * 0.36))
                .foregroundStyle(Theme.onOrange)
                .frame(width: size, height: size)
                .background(Theme.orange, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Stop timer")
    }
}
