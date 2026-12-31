import Foundation

extension AppState {
    /// All entries for a spreadsheet, oldest first. It contains no rates or amounts.
    ///
    /// Where numbers are written with a decimal comma, spreadsheets expect semicolons between the
    /// columns, so both follow `locale`.
    public func csv(calendar: Calendar, locale: Locale) -> Data {
        let comma = locale.decimalSeparator == ","
        let separator = comma ? ";" : ","
        func text(_ date: Date, _ format: String) -> String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = format
            return formatter.string(from: date)
        }
        func quoted(_ text: String) -> String {
            "\"" + text.replacing("\"", with: "\"\"") + "\""
        }

        var lines = [["Date", "Start", "End", "Hours", "Customer", "Project", "Note"]]
        for entry in records.entries.sorted(by: { ($0.start, $0.id) < ($1.start, $1.id) }) {
            let hours = String(format: "%.2f", Double(entry.billableMinutes) / 60)
            lines.append([
                text(entry.start, "yyyy-MM-dd"), text(entry.start, "HH:mm"),
                entry.end.map { text($0, "HH:mm") } ?? "",
                comma ? hours.replacing(".", with: ",") : hours,
                quoted(records.customers.first { $0.id == entry.customerId }?.name ?? ""),
                quoted(records.projects.first { $0.id == entry.projectId }?.name ?? ""),
                quoted(entry.note ?? ""),
            ])
        }
        // The byte order mark makes Excel read å, ä and ö correctly.
        return Data(("\u{FEFF}" + lines.map { $0.joined(separator: separator) }.joined(separator: "\r\n") + "\r\n").utf8)
    }
}
