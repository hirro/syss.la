import ActivityKit
import Foundation
import OSLog
import SysslaCore

/// Keeps the lock screen in step with the timer.
@MainActor
final class LockScreenTimer {
    private var shown: TimerAttributes.ContentState?
    private var isFirst = true
    private var latest: Task<Void, Never>?

    /// Returns when the lock screen shows `state`.
    func show(_ state: AppState, now: Date) async {
        let content = state.activeTimer.map { timer in
            let calendar = Calendar.app
            let earlier = state.records.entries
                .filter { calendar.isDate($0.start, inSameDayAs: timer.start) }.totalMinutes
            return TimerAttributes.ContentState(
                name: state.name(of: timer.work), start: timer.start,
                todayStart: calendar.isDate(timer.start, inSameDayAs: now)
                    ? timer.start.addingTimeInterval(Double(-earlier) * 60) : nil)
        }
        if isFirst || content != shown {
            isFirst = false
            shown = content
            let previous = latest
            latest = Task {
                await previous?.value  // Keep the order when changes follow each other quickly.
                await Self.apply(content)
            }
        }
        await latest?.value
    }

    private nonisolated static func apply(_ content: TimerAttributes.ContentState?) async {
        var activities = Activity<TimerAttributes>.activities
        guard let content else {
            for activity in activities { await activity.end(nil, dismissalPolicy: .immediate) }
            return
        }
        let new = ActivityContent(state: content, staleDate: nil)
        if activities.isEmpty {
            // Fails when the user has turned Live Activities off. The timer works without.
            do {
                _ = try Activity.request(attributes: TimerAttributes(), content: new)
            } catch {
                Logger().error("The timer is not on the lock screen: \(error, privacy: .public)")
            }
        } else {
            await activities.removeFirst().update(new)
            for activity in activities { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
