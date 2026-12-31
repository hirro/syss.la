import SwiftUI
import SysslaCore

struct CalendarScreen: View {
    @Environment(AppModel.self) private var model
    @State private var day = Calendar.app.startOfDay(for: .now)
    @State private var edited: TimeEntry?

    /// The first days of all weeks from the first entry until this week.
    private var weeks: [Date] {
        let starts = model.state.records.entries.map(\.start)
        var week = Self.week(of: min(starts.min() ?? .now, .now))
        let last = Self.week(of: max(starts.max() ?? .now, .now))
        var weeks = [week]
        while week < last {
            week = Self.week(of: Calendar.app.date(byAdding: .day, value: 7, to: week)!)
            weeks.append(week)
        }
        return weeks
    }

    private static func week(of date: Date) -> Date {
        Calendar.app.dateInterval(of: .weekOfYear, for: date)!.start
    }

    /// Swiping to another week keeps the day of the week.
    private var shownWeek: Binding<Date> {
        Binding { Self.week(of: day) } set: { new in
            let days = Calendar.app.dateComponents([.day], from: Self.week(of: day), to: new).day!
            day = Calendar.app.date(byAdding: .day, value: days, to: day)!
        }
    }

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                ScrollView {
                    VStack(spacing: 16) {
                        TabView(selection: shownWeek) {
                            ForEach(weeks, id: \.self) { week in
                                WeekStrip(week: week, day: $day, now: context.date)
                                    .padding(.horizontal, 16)
                                    .tag(week)
                            }
                        }
                        .tabViewStyle(.page(indexDisplayMode: .never))
                        .frame(height: 80)

                        HStack {
                            Text(day.dayName)
                            Spacer()
                            HoursText(minutes: model.state.minutes(on: day, in: .app, now: context.date))
                        }
                        .font(.headline)
                        .padding(.horizontal, 16)

                        DayTimeline(day: day, now: context.date) { edited = $0 }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                    }
                    .padding(.top, 8)
                }
            }
            .background(Theme.background)
            .navigationTitle("Calendar")
            .toolbar {
                if !Calendar.app.isDateInToday(day) {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Today") { day = Calendar.app.startOfDay(for: .now) }
                    }
                }
            }
            .mainToolbar(addsTime: true)
            .runningTimerBar()
            .sheet(item: $edited) { EntryEditor(entry: $0) }
        }
    }
}

private struct WeekStrip: View {
    let week: Date
    @Binding var day: Date
    let now: Date
    @Environment(AppModel.self) private var model
    @AppStorage(HoursText.setting) private var asTime = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { offset in
                cell(Calendar.app.date(byAdding: .day, value: offset, to: week)!)
            }
        }
    }

    private func cell(_ date: Date) -> some View {
        let minutes = model.state.minutes(on: date, in: .app, now: now)
        let isSelected = Calendar.app.isDate(date, inSameDayAs: day)
        return Button { day = date } label: {
            VStack(spacing: 3) {
                Text(date, format: .dateTime.weekday(.narrow)).font(.caption.weight(.medium))
                Text(date, format: .dateTime.day()).font(.title3.weight(.semibold))
                Text(short(minutes)).font(.caption.weight(.medium))
            }
            .monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: 76)
            .foregroundStyle(isSelected ? Theme.background : minutes > 0 ? Theme.text : Theme.secondary)
            .background(isSelected ? Theme.text : Theme.card, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.dayName + ", " + minutes.hours(asTime: asTime))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func short(_ minutes: Int) -> String {
        if minutes == 0 { return "–" }
        return asTime
            ? minutes.hours(asTime: true)
            : (Double(minutes) / 60).formatted(.number.precision(.fractionLength(1)))
    }
}

/// The day's entries as blocks along the hours.
private struct DayTimeline: View {
    let day: Date
    let now: Date
    let edit: (TimeEntry) -> Void
    @Environment(AppModel.self) private var model
    @AppStorage(RootView.tabSetting) private var tab = MainTab.timer
    private static let hourHeight: CGFloat = 45

    private struct Block: Identifiable {
        var id: String
        var work: Work
        var minutes: Int
        /// Hours since midnight, so 13.5 is 13:30.
        var from: Double
        var to: Double
        /// Nil for the running timer.
        var entry: TimeEntry?
    }

    private var blocks: [Block] {
        let calendar = Calendar.app
        func hour(_ date: Date) -> Double {
            guard calendar.isDate(date, inSameDayAs: day) else { return 24 }  // Past midnight.
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            return Double(parts.hour!) + Double(parts.minute!) / 60
        }
        var blocks = model.state.records.entries
            .filter { calendar.isDate($0.start, inSameDayAs: day) }
            .sorted { $0.start < $1.start }
            .map {
                let end = $0.end ?? $0.start.addingTimeInterval(Double($0.billableMinutes) * 60)
                return Block(
                    id: $0.id, work: $0.work, minutes: $0.billableMinutes, from: hour($0.start),
                    to: hour(end), entry: $0)
            }
        if let timer = model.state.activeTimer, calendar.isDate(timer.start, inSameDayAs: day) {
            blocks.append(
                Block(
                    id: "running", work: timer.work,
                    minutes: timer.stopped(at: now).billableMinutes, from: hour(timer.start),
                    to: hour(max(now, timer.start))))
        }
        return blocks
    }

    var body: some View {
        let blocks = blocks
        let first = min(7, Int(blocks.map(\.from).min() ?? 7))
        let last = max(17, Int((blocks.map(\.to).max() ?? 17).rounded(.up)))
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                ForEach(first...last, id: \.self) { hour in
                    HStack(spacing: 8) {
                        Text(label(hour)).font(.caption).foregroundStyle(Theme.secondary)
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                            .frame(width: 40, alignment: .leading)
                        Rectangle().fill(Theme.line).frame(height: 1)
                    }
                    .frame(height: Self.hourHeight)
                    .accessibilityHidden(true)
                }
            }
            // Puts the line of the first hour at the top.
            .offset(y: -Self.hourHeight / 2)

            ForEach(blocks) { block in
                button(block)
                    .frame(height: max(22, (block.to - block.from) * Self.hourHeight - 2))
                    .padding(.leading, 48)
                    .offset(y: (block.from - Double(first)) * Self.hourHeight + 1)
            }
        }
        .frame(height: CGFloat(last - first) * Self.hourHeight + 24, alignment: .top)
    }

    private func label(_ hour: Int) -> String {
        guard let date = Calendar.app.date(bySettingHour: hour % 24, minute: 0, second: 0, of: day)
        else { return "" }
        return date.timeOfDay
    }

    private func button(_ block: Block) -> some View {
        let isShort = (block.to - block.from) * Self.hourHeight < 34
        return Button {
            if let entry = block.entry { edit(entry) } else { tab = .timer }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Text(model.state.name(of: block.work)).lineLimit(1)
                Spacer(minLength: 0)
                HoursText(minutes: block.minutes)
            }
            .font((isShort ? Font.caption : .subheadline).weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, isShort ? 2 : 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .foregroundStyle(block.entry == nil ? Theme.onOrange : Theme.text)
            .background {
                let shape = RoundedRectangle(cornerRadius: isShort ? 6 : 12)
                if block.entry == nil {
                    shape.fill(Theme.orange)
                } else {
                    // The customer's color, darkened so that white text is easy to read on it.
                    shape.fill(Theme.background)
                    shape.fill(model.state.color(of: block.work.customerId).opacity(0.38))
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
