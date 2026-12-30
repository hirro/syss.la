import Foundation
import Testing

@testable import SysslaCore

@Suite struct ReportTests {
    struct Expected: Decodable {
        struct Line: Decodable, Equatable {
            var customerId: String
            var minutes: Int
            var amount: Double?
            var currency: String?
        }
        var timeZone: String
        var year: Int
        var month: Int
        var totalMinutes: Int
        var customers: [Line]
    }

    @Test func matchesTheSharedReport() throws {
        let data = try Data(contentsOf: sharedFolder.appending(path: "expected/report-2025-11.json"))
        let expected = try JSONDecoder().decode(Expected.self, from: data)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: expected.timeZone)!
        let day = calendar.date(from: DateComponents(year: expected.year, month: expected.month, day: 15))!

        let report = Report(
            records: try StorageLayout.read(exampleFiles()).records,
            period: calendar.dateInterval(of: .month, for: day)!)

        #expect(report.totalMinutes == expected.totalMinutes)
        let lines = report.customers.map {
            Expected.Line(
                customerId: $0.customerId, minutes: $0.minutes, amount: $0.amount,
                currency: $0.amount == nil ? nil : $0.currency)
        }
        #expect(lines == expected.customers)
        #expect(report.totals.map(\.currency) == ["EUR", "SEK"])
        #expect(report.customers[0].projects.map(\.minutes) == [60, 20, 135])
    }

    @Test func unchangedTimesKeepTheStoredDuration() {
        var paused = entry("1", minutes: 150)
        paused.durationMinutes = 135
        paused.setTimes(start: paused.start, end: paused.end!)
        #expect(paused.billableMinutes == 135)
        paused.setTimes(start: paused.start, end: paused.end!.addingTimeInterval(600))
        #expect(paused.billableMinutes == 160)
    }
}
