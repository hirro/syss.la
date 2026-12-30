import Foundation
import SysslaCore

extension Int {
    /// Minutes as decimal hours, for example "7.50 h".
    var asHours: String {
        (Double(self) / 60).formatted(.number.precision(.fractionLength(2))) + " h"
    }
}

extension AppState {
    func customerName(_ id: String) -> String {
        records.customers.first { $0.id == id }?.name ?? "Unknown customer"
    }

    func projectName(_ id: String?) -> String? {
        records.projects.first { $0.id == id }?.name
    }
}

extension String {
    /// Nil when there is nothing but whitespace.
    var trimmedOrNil: String? {
        let text = trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
