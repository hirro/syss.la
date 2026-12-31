import Foundation
import Testing

@testable import SysslaCore

private let stockholm: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Stockholm")!
    return calendar
}()

@Suite struct WorkTests {
    @Test func recentWorkHasNoRepeatsOrArchivedCustomers() {
        let state = AppState(records: example)
        // Newest first: acme without a project, an archived customer, Nordwind, support, shop.
        #expect(
            state.recentWork(limit: 3) == [
                Work(customerId: "acme"), Work(customerId: "nordwind"),
                Work(customerId: "acme", projectId: "support"),
            ])
        #expect(state.name(of: Work(customerId: "acme", projectId: "shop")) == "Acme Corp, Web shop")
        #expect(state.name(of: Work(customerId: "nordwind")) == "Nordwind GmbH")
    }

    @Test func groupsByTheUsersOwnMonths() {
        let months = AppState(records: example).entries(by: .month, in: stockholm)
        #expect(months.map { $0.entries.map(\.id) } == [["6"], ["5", "4", "3", "2", "1"]])
    }

    @Test func aDayIncludesTheRunningTimer() {
        var state = AppState(records: example)
        let now = date("2025-11-10T17:00:00Z")
        #expect(state.minutes(on: now, in: stockholm, now: now) == 225)
        state.startTimer(customerId: "acme", projectId: nil, note: nil, at: now.addingTimeInterval(-600))
        #expect(state.minutes(on: now, in: stockholm, now: now) == 235)
        #expect(state.minutes(on: date("2025-11-11T12:00:00Z"), in: stockholm, now: now) == 0)
    }

    @Test func customersGetDifferentColors() {
        let customers = (0..<10).map { Customer(id: "customer \($0 * 8)", name: "") }
        let colors = AppState(records: Records(customers: customers)).colorNumbers(count: 8)
        #expect(colors.count == 10)
        #expect(Set(colors.values).count == 8)
    }

    @Test func exportsForSwedishAndEnglishSpreadsheets() {
        var records = example
        records.entries = [entry("1", minutes: 75, project: "shop", note: "Said \"hi\"; left")]
        let state = AppState(records: records)
        let swedish = String(decoding: state.csv(calendar: stockholm, locale: Locale(identifier: "sv_SE")), as: UTF8.self)
        #expect(swedish.hasSuffix("2025-11-10;09:00;10:15;1,25;\"Acme Corp\";\"Web shop\";\"Said \"\"hi\"\"; left\"\r\n"))
        #expect(!swedish.contains("950"))
        let english = String(decoding: state.csv(calendar: stockholm, locale: Locale(identifier: "en_US")), as: UTF8.self)
        #expect(english.contains("2025-11-10,09:00,10:15,1.25,"))
    }
}

@Suite struct EntryTimesTests {
    private func times(_ start: String, _ end: String) -> EntryTimes {
        EntryTimes(start: date(start), end: date(end), calendar: stockholm)
    }

    @Test func anEndBeforeTheStartIsTheNextDay() {
        var times = times("2025-11-10T08:00:00Z", "2025-11-10T10:00:00Z")
        times.setEnd(date("2020-01-01T00:30:00Z"))  // 01:30 in Stockholm
        #expect(times.end == date("2025-11-11T00:30:00Z"))
        times.setStart(date("2020-01-01T00:00:00Z"))  // 01:00
        #expect(times.start == date("2025-11-10T00:00:00Z"))
        #expect(times.end == date("2025-11-10T00:30:00Z"))
    }

    @Test func movingTheDayKeepsTheTimesAcrossDaylightSaving() {
        var times = times("2025-10-24T21:00:00Z", "2025-10-25T00:00:00Z")  // 23:00 to 02:00
        times.setDay(date("2025-10-27T12:00:00Z"))
        #expect(times.start == date("2025-10-27T22:00:00Z"))
        #expect(times.end == date("2025-10-28T01:00:00Z"))
    }

    @Test func theStepsNeverCross() {
        var times = times("2025-11-10T08:00:00Z", "2025-11-10T08:05:00Z")
        times.moveStart(minutes: 5)
        times.moveEnd(minutes: -5)
        #expect(times.end.timeIntervalSince(times.start) == 300)
        times.moveStart(minutes: -5)
        times.moveEnd(minutes: 5)
        #expect(times.end.timeIntervalSince(times.start) == 900)
    }
}
