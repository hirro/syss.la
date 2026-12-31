import Foundation

/// The start and end of an entry while it is edited. The end is always after the start, on the
/// same day or the next, so that work past midnight needs no second date.
public struct EntryTimes: Equatable, Sendable {
    public private(set) var start: Date
    public private(set) var end: Date
    private let calendar: Calendar

    public init(start: Date, end: Date, calendar: Calendar) {
        self.start = start
        self.end = end
        self.calendar = calendar
    }

    /// Takes the time of day from `time`. The date and the time of the end stay.
    public mutating func setStart(_ time: Date) {
        start = self.time(time, onDayOf: start)
        setEnd(end)
    }

    /// Takes the time of day from `time`.
    public mutating func setEnd(_ time: Date) {
        end = self.time(time, onDayOf: start)
        if end <= start {
            end = self.time(time, onDayOf: calendar.date(byAdding: .day, value: 1, to: start)!)
        }
    }

    /// Moves both to another day.
    public mutating func setDay(_ day: Date) {
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: day)
        ).day!
        start = calendar.date(byAdding: .day, value: days, to: start)!
        end = calendar.date(byAdding: .day, value: days, to: end)!
    }

    /// Moves the start, but never to or past the end.
    public mutating func moveStart(minutes: Int) {
        let new = start.addingTimeInterval(Double(minutes) * 60)
        if new < end { start = new }
    }

    /// Moves the end, but never to or past the start.
    public mutating func moveEnd(minutes: Int) {
        let new = end.addingTimeInterval(Double(minutes) * 60)
        if new > start { end = new }
    }

    private func time(_ time: Date, onDayOf day: Date) -> Date {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: time)
        return calendar.date(
            bySettingHour: parts.hour!, minute: parts.minute!, second: parts.second!, of: day)
            ?? day
    }
}
