import Foundation

@testable import SysslaCore

func date(_ text: String) -> Date { try! Date.ISO8601FormatStyle().parse(text) }

func entry(
    _ id: String, _ start: String = "2025-11-10T08:00:00Z", minutes: Double = 60,
    customer: String = "acme", project: String? = nil, note: String? = nil
) -> TimeEntry {
    let start = date(start)
    return TimeEntry(
        id: id, customerId: customer, projectId: project, start: start,
        end: start.addingTimeInterval(minutes * 60), note: note)
}

/// Two currencies, a customer without a rate, a pause, and entries around both ends of November
/// in Stockholm.
let example: Records = {
    var paused = entry("2", "2025-11-10T08:00:00Z", minutes: 150, project: "shop")
    paused.durationMinutes = 135
    return Records(
        customers: [
            Customer(id: "acme", name: "Acme Corp", rate: 950, billingAddress: "Storgatan 1\n111 22 Stockholm"),
            Customer(id: "nordwind", name: "Nordwind GmbH", rate: 87.5, currency: "EUR", vat: 0),
            Customer(id: "forening", name: "Förening utan timpris", archived: true),
        ],
        projects: [
            Project(id: "shop", customerId: "acme", name: "Web shop", code: "WEB"),
            Project(id: "support", customerId: "acme", name: "Support"),
        ],
        entries: [
            entry("1", "2025-10-31T23:10:00Z", note: "1 November in Stockholm, 31 October in UTC"),
            paused,
            entry("3", "2025-11-10T12:00:00Z", minutes: 20, project: "support"),
            entry("4", "2025-11-10T14:00:00Z", minutes: 70, customer: "nordwind"),
            entry("5", "2025-11-30T11:00:00Z", minutes: 45, customer: "forening", note: "Möte"),
            entry("6", "2025-11-30T23:10:00Z", minutes: 30, note: "1 December in Stockholm"),
        ])
}()
