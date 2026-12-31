import SwiftUI
import SysslaCore

/// Changes an entry, or adds one by hand.
struct EntryEditor: View {
    /// Nil for a new entry.
    let entry: TimeEntry?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var work: Work?
    @State private var times: EntryTimes
    @State private var note: String
    @State private var isDeleting = false

    init(entry: TimeEntry?) {
        self.entry = entry
        let now = Calendar.app.dateInterval(of: .minute, for: .now)!.start
        let start = entry?.start ?? now.addingTimeInterval(-3600)
        let end = entry.map {
            $0.end ?? $0.start.addingTimeInterval(Double($0.billableMinutes) * 60)
        }
        _work = State(initialValue: entry?.work)
        _times = State(initialValue: EntryTimes(start: start, end: end ?? now, calendar: .app))
        _note = State(initialValue: entry?.note ?? "")
    }

    /// The entry with the changes, or nil when no project is chosen.
    private var result: TimeEntry? {
        guard let work else { return nil }
        var result =
            entry ?? TimeEntry(customerId: work.customerId, start: times.start, end: times.end)
        result.customerId = work.customerId
        result.projectId = work.projectId
        result.note = note.trimmedOrNil
        result.setTimes(start: times.start, end: times.end)
        return result
    }

    private var minutes: Int {
        result?.billableMinutes ?? Int((times.end.timeIntervalSince(times.start) / 60).rounded())
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        WorkChooser(selected: work ?? Work(customerId: "")) { work = $0 }
                    } label: {
                        HStack(spacing: 12) {
                            if let work { Dot(color: model.state.color(of: work.customerId)) }
                            Text(work.map(model.state.name(of:)) ?? "Choose project").fontWeight(.semibold)
                        }
                        .frame(minHeight: 44)
                    }
                    DatePicker(
                        "Date", selection: Binding { times.start } set: { times.setDay($0) },
                        displayedComponents: .date)
                }
                .listRowBackground(Theme.card)

                Section {
                    HStack(spacing: 10) {
                        TimeTile(title: "Start", time: Binding { times.start } set: { times.setStart($0) }) {
                            times.moveStart(minutes: $0)
                        }
                        TimeTile(title: "End", time: Binding { times.end } set: { times.setEnd($0) }) {
                            times.moveEnd(minutes: $0)
                        }
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section {
                    TextField("Note", text: $note, axis: .vertical).frame(minHeight: 44)
                } header: {
                    Text("What did you do?").font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.secondary).textCase(nil)
                }
                .listRowBackground(Theme.card)

                Section {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Total").font(.headline)
                        Spacer()
                        HoursText(minutes: minutes).font(.system(size: 40, weight: .bold))
                    }
                    .listRowBackground(Color.clear)
                }

                if let entry {
                    Section {
                        Button("Delete entry") { isDeleting = true }
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.destructive)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .confirmationDialog("Delete this entry?", isPresented: $isDeleting) {
                                Button("Delete entry", role: .destructive) {
                                    model.update { $0.records.entries.removeAll { $0.id == entry.id } }
                                    dismiss()
                                }
                            }
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .cards()
            .navigationTitle(entry == nil ? "Add time" : "Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let result { model.update { $0.records.entries.upsert(result) } }
                        dismiss()
                    }
                    .disabled(result == nil)
                }
            }
            .onAppear {
                // Most often, time is added for what was worked on last.
                if entry == nil, work == nil { work = model.state.recentWork(limit: 1).first }
            }
        }
    }
}

private struct TimeTile: View {
    let title: String
    @Binding var time: Date
    let move: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.subheadline).foregroundStyle(Theme.secondary)
            DatePicker(title, selection: $time, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .scaleEffect(1.3, anchor: .leading)
                .frame(minHeight: 44)
            HStack(spacing: 8) {
                step(-5, "−5", "\(title) 5 minutes earlier")
                step(5, "+5", "\(title) 5 minutes later")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: .rect(cornerRadius: 18))
    }

    private func step(_ minutes: Int, _ label: String, _ spoken: String) -> some View {
        Button { move(minutes) } label: {
            Text(label).font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.button, in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken)
    }
}
