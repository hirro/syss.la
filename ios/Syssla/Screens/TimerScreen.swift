import SwiftUI
import SysslaCore

struct TimerScreen: View {
    @Environment(AppModel.self) private var model
    @State private var edited: TimeEntry?

    var body: some View {
        let days = model.state.entries(by: .day, in: .app)
        let today = Calendar.app.startOfDay(for: .now)
        NavigationStack {
            List {
                Section {
                    ForEach(days.first { $0.start == today }?.entries ?? [], content: row)
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Today").font(.headline)
                        Spacer()
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            HoursText(minutes: model.state.minutes(on: today, in: .app, now: context.date))
                                .font(.largeTitle.bold())
                        }
                    }
                    .dayHeader()
                }
                ForEach(days.filter { $0.start != today }) { day in
                    Section {
                        ForEach(day.entries, content: row)
                    } header: {
                        HStack {
                            Text(day.start, format: .dateTime.weekday(.wide).day().month(.wide))
                            Spacer()
                            HoursText(minutes: day.entries.totalMinutes)
                        }
                        .font(.headline)
                        .dayHeader()
                    }
                }
            }
            .cards()
            .navigationTitle("Timer")
            .mainToolbar(addsTime: true)
            .safeAreaInset(edge: .bottom) {
                Group {
                    if let timer = model.state.activeTimer {
                        RunningTimer(timer: timer)
                    } else {
                        StartPanel()
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
                .fadesContentBehind()
            }
            .sheet(item: $edited) { EntryEditor(entry: $0) }
        }
    }

    private func row(_ entry: TimeEntry) -> some View {
        EntryRow(entry: entry) {
            edited = entry
        } start: {
            model.start(entry.work)
        }
        .listRowBackground(Theme.card)
        .listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 0))
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive) {
                model.update { $0.records.entries.removeAll { $0.id == entry.id } }
            }
        }
    }
}

extension View {
    fileprivate func dayHeader() -> some View {
        foregroundStyle(Theme.text)
            .textCase(nil)
            .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 8, trailing: 4))
    }
}

private struct EntryRow: View {
    let entry: TimeEntry
    let edit: () -> Void
    let start: () -> Void
    @Environment(AppModel.self) private var model

    private var details: String {
        var text = entry.start.timeOfDay
        if let end = entry.end { text += "–" + end.timeOfDay }
        if let note = entry.note { text += "  " + note }
        return text
    }

    var body: some View {
        let name = model.state.name(of: entry.work)
        HStack(spacing: 0) {
            Button(action: edit) {
                HStack(spacing: 12) {
                    Dot(color: model.state.color(of: entry.customerId))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(name).font(.callout.weight(.semibold))
                        Text(details).font(.subheadline).foregroundStyle(Theme.secondary)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                    HoursText(minutes: entry.billableMinutes).font(.callout.weight(.semibold))
                }
                .frame(minHeight: 68)
                .contentShape(.rect)
            }
            .accessibilityHint("Edits the entry")
            Button(action: start) {
                Image(systemName: "play.fill").font(.footnote)
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 48, height: 48)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Start \(name) again")
            // Archived work can't be started.
            .disabled(!model.state.isActive(entry.work))
        }
        // Without a style of their own, a tap anywhere in the row would press both buttons.
        .buttonStyle(.plain)
    }
}

private struct RunningTimer: View {
    let timer: ActiveTimer
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.state.name(of: timer.work)).font(.callout.weight(.semibold)).lineLimit(1)
                Text(timer.start, style: .timer)
                    .font(.system(size: 44, weight: .bold)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text("Started \(timer.start.timeOfDay)").font(.subheadline.weight(.medium))
            }
            Spacer(minLength: 0)
            Button { model.stopTimer() } label: {
                Image(systemName: "stop.fill").font(.system(size: 28))
                    .foregroundStyle(.white)
                    .frame(width: 76, height: 76)
                    .background(Theme.onOrange, in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stop timer")
        }
        .padding(EdgeInsets(top: 16, leading: 20, bottom: 16, trailing: 16))
        .foregroundStyle(Theme.onOrange)
        .background(Theme.orange, in: .rect(cornerRadius: 28))
    }
}

/// Starts the last project again with one tap.
private struct StartPanel: View {
    @Environment(AppModel.self) private var model
    @State private var isChoosing = false

    var body: some View {
        let recent = model.state.recentWork(limit: 2)
        VStack(spacing: 8) {
            Button {
                if let last = recent.first { model.start(last) } else { isChoosing = true }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "play.fill").font(.title2)
                    if let last = recent.first {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Start again").font(.subheadline.weight(.medium))
                            Text(model.state.name(of: last)).font(.headline).lineLimit(1)
                        }
                    } else {
                        Text("Start timer").font(.headline)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .frame(height: 68)
                .foregroundStyle(Theme.onOrange)
                .background(Theme.orange, in: .rect(cornerRadius: 20))
            }
            if !recent.isEmpty {
                HStack(spacing: 8) {
                    if recent.count > 1 {
                        Button { model.start(recent[1]) } label: {
                            Text(model.state.name(of: recent[1])).lineLimit(1)
                                .padding(.horizontal, 14)
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .background(Theme.button, in: .rect(cornerRadius: 18))
                        }
                        .accessibilityLabel("Start \(model.state.name(of: recent[1]))")
                    }
                    Button { isChoosing = true } label: {
                        Text("Other")
                            .padding(.horizontal, 22)
                            .frame(maxWidth: recent.count > 1 ? nil : .infinity, minHeight: 50)
                            .background(Theme.button, in: .rect(cornerRadius: 18))
                    }
                    .accessibilityLabel("Start another project")
                }
                .font(.subheadline.weight(.semibold))
            }
        }
        .buttonStyle(.plain)
        .padding(10)
        .background(Theme.raised, in: .rect(cornerRadius: 28))
        .sheet(isPresented: $isChoosing) {
            NavigationStack {
                WorkChooser { model.start($0) }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { isChoosing = false }
                        }
                    }
            }
        }
    }
}
