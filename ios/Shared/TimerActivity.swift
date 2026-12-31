import ActivityKit
import AppIntents
import Foundation

/// The running timer as shown on the lock screen and in the Dynamic Island.
struct TimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Customer and project.
        var name: String
        var start: Date
        /// The start moved back by the time already worked today, so that counting from here gives
        /// today's total. Nil when the timer was started on an earlier day.
        var todayStart: Date?
    }
}

/// Stops the timer from the lock screen. The system runs it in the app, not in the widget.
struct StopTimerIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop timer"
    static let isDiscoverable = false

    @MainActor static var stop: (() async -> Void)?

    @MainActor func perform() async throws -> some IntentResult {
        await Self.stop?()
        return .result()
    }
}
