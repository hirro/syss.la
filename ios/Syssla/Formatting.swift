import SwiftUI
import SysslaCore

extension Calendar {
    /// The user's calendar, with weeks that start on Monday.
    static var app: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar
    }
}

extension Int {
    /// Minutes as "7.50 h", or as "7:30".
    func hours(asTime: Bool) -> String {
        asTime
            ? "\(self / 60):" + (self % 60).formatted(.number.precision(.integerLength(2)))
            : (Double(self) / 60).formatted(.number.precision(.fractionLength(2))) + " h"
    }
}

/// Minutes in the notation that is chosen in Settings.
struct HoursText: View {
    static let setting = "showsHoursAsTime"

    let minutes: Int
    var suffix = ""
    @AppStorage(setting) private var asTime = false

    var body: some View {
        Text(minutes.hours(asTime: asTime) + suffix).monospacedDigit()
    }
}

extension Date {
    var timeOfDay: String { formatted(date: .omitted, time: .shortened) }

    /// For example "Today, 30 December" or "Monday 28 December".
    var dayName: String {
        Calendar.app.isDateInToday(self)
            ? "Today, " + formatted(.dateTime.day().month(.wide))
            : formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}

extension Double {
    /// Reads a number that the user typed.
    init?(typed text: String) {
        guard let number = try? Double(text.trimmingCharacters(in: .whitespaces), format: .number)
        else { return nil }
        self = number
    }

    /// The number as the user would type it.
    var typed: String { formatted(.number.grouping(.never)) }
}

extension String {
    /// Nil when there is nothing but whitespace.
    var trimmedOrNil: String? {
        let text = trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

extension AppState {
    /// Each customer keeps its own color. Customers that are not billable are gray.
    func color(of customerId: String) -> Color {
        guard let customer = records.customers.first(where: { $0.id == customerId }),
            customer.billableRate != nil,
            let number = colorNumbers(count: Theme.customers.count)[customerId]
        else { return Theme.notBillable }
        return Theme.customers[number]
    }
}
