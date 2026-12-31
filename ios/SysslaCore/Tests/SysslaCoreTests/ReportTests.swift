import Foundation
import Testing

@testable import SysslaCore

@Suite struct ReportTests {
    @Test func reportsAMonth() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let report = Report(
            records: example,
            period: calendar.dateInterval(of: .month, for: date("2025-11-15T12:00:00Z"))!)

        #expect(report.totalMinutes == 330)
        #expect(report.billableMinutes == 285)
        #expect(report.customers.map(\.customerId) == ["acme", "forening", "nordwind"])
        #expect(report.customers.map(\.minutes) == [215, 45, 70])
        #expect(report.customers.map(\.amount) == [3404.17, nil, 102.08])
        #expect(report.customers[0].projects.map(\.minutes) == [60, 20, 135])
        #expect(report.totals.map(\.currency) == ["EUR", "SEK"])
        #expect(report.totals.map(\.amount) == [102.08, 3404.17])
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
