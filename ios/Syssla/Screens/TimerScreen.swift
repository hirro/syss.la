import SwiftUI
import SysslaCore

struct TimerScreen: View {
    @Environment(AppModel.self) private var model
    @State private var isStarting = false
    @State private var editor: EntryEditor.Draft?

    private var days: [(day: Date, entries: [TimeEntry])] {
        Dictionary(grouping: model.state.records.entries) { Calendar.current.startOfDay(for: $0.start) }
            .map { ($0, $1.sorted { $0.start > $1.start }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let timer = model.state.activeTimer {
                        RunningTimerRow(timer: timer)
                    } else if model.state.activeCustomers.isEmpty {
                        Text("Add a customer to start tracking time.").foregroundStyle(.secondary)
                    } else {
                        Button("Start timer", systemImage: "play.fill") { isStarting = true }
                    }
                }
                ForEach(days, id: \.day) { day, entries in
                    Section {
                        ForEach(entries) { entry in
                            Button { editor = .init(entry) } label: { EntryRow(entry: entry) }
                                .foregroundStyle(.primary)
                                .swipeActions(edge: .leading) {
                                    Button("Continue", systemImage: "play.fill") { resume(entry) }
                                        .tint(.accentColor)
                                }
                                .swipeActions {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        delete(entry)
                                    }
                                }
                        }
                    } header: {
                        HStack {
                            Text(day, format: .dateTime.weekday().day().month())
                            Spacer()
                            Text(entries.totalMinutes.asHours).monospacedDigit()
                        }
                    }
                }
            }
            .navigationTitle("Timer")
            .toolbar {
                Button("Add entry", systemImage: "plus") {
                    editor = .new(customerId: model.state.activeCustomers.first?.id)
                }
                .disabled(model.state.activeCustomers.isEmpty)
            }
            .sheet(isPresented: $isStarting) { StartTimerSheet() }
            .sheet(item: $editor) { EntryEditor(draft: $0) }
        }
    }

    private func resume(_ entry: TimeEntry) {
        model.update {
            $0.startTimer(
                customerId: entry.customerId, projectId: entry.projectId, note: entry.note, at: .now)
        }
    }

    private func delete(_ entry: TimeEntry) {
        model.update { $0.records.entries.removeAll { $0.id == entry.id } }
    }
}

private struct RunningTimerRow: View {
    let timer: ActiveTimer
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(timer.start, style: .timer).font(.largeTitle).monospacedDigit()
                WorkLabel(customerId: timer.customerId, projectId: timer.projectId, note: timer.note)
            }
            Spacer()
            Button("Stop timer", systemImage: "stop.circle.fill") {
                model.update { $0.stopTimer(at: .now) }
            }
            .labelStyle(.iconOnly)
            .font(.system(size: 44))
            .foregroundStyle(.red)
            .buttonStyle(.plain)
        }
    }
}

private struct EntryRow: View {
    let entry: TimeEntry

    var body: some View {
        HStack {
            WorkLabel(customerId: entry.customerId, projectId: entry.projectId, note: entry.note)
            Spacer()
            VStack(alignment: .trailing) {
                Text(entry.billableMinutes.asHours)
                // A range can't run backwards, and imported entries are not checked.
                if let end = entry.end, end >= entry.start {
                    Text(entry.start..<end, format: .interval.hour().minute())
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .monospacedDigit()
        }
        .contentShape(.rect)
    }
}

/// What the time was spent on: customer, project and note.
private struct WorkLabel: View {
    let customerId: String
    let projectId: String?
    let note: String?
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading) {
            Text(model.state.customerName(customerId))
            let details = [model.state.projectName(projectId), note].compactMap(\.self)
            if !details.isEmpty {
                Text(details.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct StartTimerSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var customerId = ""
    @State private var projectId: String?
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                WorkPicker(customerId: $customerId, projectId: $projectId)
                TextField("Note", text: $note)
            }
            .navigationTitle("Start timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        model.update {
                            $0.startTimer(
                                customerId: customerId, projectId: projectId, note: note.trimmedOrNil,
                                at: .now)
                        }
                        dismiss()
                    }
                    .disabled(customerId.isEmpty)
                }
            }
            .onAppear {
                // Most often, work continues for the customer of the latest entry.
                let latest = model.state.records.entries.max { $0.start < $1.start }
                let customers = model.state.activeCustomers
                if let latest, customers.contains(where: { $0.id == latest.customerId }) {
                    customerId = latest.customerId
                } else {
                    customerId = customers.first?.id ?? ""
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// Picks a customer and one of its projects.
struct WorkPicker: View {
    @Binding var customerId: String
    @Binding var projectId: String?
    @Environment(AppModel.self) private var model

    /// Archived choices are only offered while they are selected.
    private var customers: [Customer] {
        let state = model.state
        return state.activeCustomers + state.records.customers.filter { $0.isArchived && $0.id == customerId }
    }

    private var projects: [Project] {
        let state = model.state
        return state.activeProjects(of: customerId)
            + state.records.projects.filter { $0.isArchived && $0.id == projectId }
    }

    var body: some View {
        Picker("Customer", selection: $customerId) {
            if !customers.contains(where: { $0.id == customerId }) {
                Text(model.state.customerName(customerId)).tag(customerId)
            }
            ForEach(customers) { Text($0.name).tag($0.id) }
        }
        .onChange(of: customerId) {
            if !projects.contains(where: { $0.id == projectId && $0.customerId == customerId }) {
                projectId = nil
            }
        }
        if !projects.isEmpty {
            Picker("Project", selection: $projectId) {
                Text("None").tag(String?.none)
                ForEach(projects) { Text($0.name).tag(Optional($0.id)) }
            }
        }
    }
}
