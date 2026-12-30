import SwiftUI
import SysslaCore

struct EntryEditor: View {
    struct Draft: Identifiable {
        let id = UUID()
        /// Nil for a new entry.
        var original: TimeEntry?
        var customerId: String
        var projectId: String?
        var start: Date
        var end: Date
        var note: String

        init(_ entry: TimeEntry) {
            original = entry
            customerId = entry.customerId
            projectId = entry.projectId
            start = entry.start
            end = entry.end ?? entry.start.addingTimeInterval(Double(entry.billableMinutes) * 60)
            note = entry.note ?? ""
        }

        static func new(customerId: String?) -> Draft {
            let now = Calendar.current.dateInterval(of: .minute, for: .now)!.start
            var draft = Draft(
                TimeEntry(customerId: customerId ?? "", start: now.addingTimeInterval(-3600), end: now))
            draft.original = nil
            return draft
        }

        var entry: TimeEntry {
            var entry =
                original ?? TimeEntry(customerId: customerId, start: start, end: end)
            entry.customerId = customerId
            entry.projectId = projectId
            entry.note = note.trimmedOrNil
            // An entry without an end keeps its stored duration unless the times are changed.
            if original.map({ Draft($0) }).map({ $0.start != start || $0.end != end }) ?? true {
                entry.setTimes(start: start, end: end)
            }
            return entry
        }
    }

    @State var draft: Draft
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section { WorkPicker(customerId: $draft.customerId, projectId: $draft.projectId) }
                Section {
                    DatePicker("Start", selection: $draft.start)
                    DatePicker("End", selection: $draft.end)
                    LabeledContent("Duration", value: draft.entry.billableMinutes.asHours)
                } footer: {
                    if draft.end < draft.start { Text("The end is before the start.").foregroundStyle(.red) }
                }
                Section { TextField("Note", text: $draft.note, axis: .vertical) }
                if let original = draft.original {
                    Section {
                        Button("Delete entry", role: .destructive) {
                            model.update { $0.records.entries.removeAll { $0.id == original.id } }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(draft.original == nil ? "New entry" : "Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        model.update { $0.records.entries.upsert(draft.entry) }
                        dismiss()
                    }
                    .disabled(draft.customerId.isEmpty || draft.end < draft.start)
                }
            }
        }
    }
}
