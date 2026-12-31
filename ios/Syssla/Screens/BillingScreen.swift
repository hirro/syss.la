import SwiftUI
import SysslaCore

/// What to invoice, month by month.
struct BillingScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AmountLock.self) private var amounts
    /// The open month. Nil opens the newest one.
    @State private var open: Date?
    @State private var isClosed = false

    var body: some View {
        let months = model.state.entries(by: .month, in: .app)
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    LockBanner().padding(.bottom, 4)
                    if months.isEmpty {
                        ContentUnavailableView(
                            "No hours yet", systemImage: "doc.text",
                            description: Text("Your hours show up here by month, ready to invoice."))
                    }
                    ForEach(months) { month in
                        let isOpen = !isClosed && month.start == (open ?? months.first?.start)
                        MonthView(month: month, isOpen: isOpen) {
                            withAnimation(.snappy) {
                                open = month.start
                                isClosed = isOpen
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Theme.background)
            .navigationTitle("Billing")
            .mainToolbar()
            .runningTimerBar()
            .onDisappear { amounts.lock() }
        }
    }
}

private struct LockBanner: View {
    @Environment(AmountLock.self) private var amounts

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: amounts.isUnlocked ? "lock.open" : "lock").accessibilityHidden(true)
            Text(amounts.isUnlocked ? "Amounts are showing" : "Amounts are hidden").font(.subheadline)
            Spacer()
            AmountLockButton()
        }
        .padding(.leading, 16)
        .padding(.trailing, 20)
        .frame(minHeight: 52)
        .background(Theme.card, in: .rect(cornerRadius: 18))
    }
}

private struct MonthView: View {
    let month: Period
    let isOpen: Bool
    let toggle: () -> Void
    @Environment(AppModel.self) private var model

    private var name: String {
        let isThisYear = Calendar.app.isDate(month.start, equalTo: .now, toGranularity: .year)
        let format = Date.FormatStyle.dateTime.month(.wide)
        return month.start.formatted(isThisYear ? format : format.year())
    }

    var body: some View {
        let report = Report(
            records: model.state.records,
            period: Calendar.app.dateInterval(of: .month, for: month.start)!)
        VStack(spacing: 0) {
            Button(action: toggle) {
                HStack {
                    Text(name).font(.title2.bold())
                    Spacer()
                    HoursText(minutes: report.billableMinutes, suffix: " billable").font(.headline)
                }
                .padding(.horizontal, 4)
                .frame(minHeight: 64)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Closes the month" : "Opens the month")

            if isOpen {
                VStack(spacing: 0) {
                    ForEach(report.customers) { customer in
                        CustomerSection(customer: customer, month: name)
                        Rectangle().fill(Theme.background).frame(height: 1)
                    }
                    HStack(alignment: .firstTextBaseline) {
                        Text("To invoice, excl. VAT").font(.subheadline)
                        Spacer()
                        VStack(alignment: .trailing) {
                            if report.totals.isEmpty { Text("–") }
                            ForEach(report.totals) {
                                AmountText(amount: $0.amount, currency: $0.currency)
                            }
                        }
                        .font(.title3.bold())
                    }
                    .fontWeight(.semibold)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(minHeight: 60)
                }
                .background(Theme.card, in: .rect(cornerRadius: 22))
            }
        }
    }
}

private struct CustomerSection: View {
    let customer: Report.CustomerLine
    let month: String
    @Environment(AppModel.self) private var model
    @AppStorage(HoursText.setting) private var asTime = false

    private var name: String { customer.name ?? "Unknown customer" }

    private func name(of project: Report.ProjectLine) -> String {
        project.name ?? (project.projectId == nil ? "No project" : "Unknown project")
    }

    /// What is sent to others. It never contains money.
    private var sharedText: String {
        let lines = customer.projects.map { "\(name(of: $0)): \($0.minutes.hours(asTime: asTime))" }
        return (["\(name), \(month)"] + lines + ["Total: \(customer.minutes.hours(asTime: asTime))"])
            .joined(separator: "\n")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Dot(color: model.state.color(of: customer.customerId))
                Text(name)
                Spacer()
                HoursText(minutes: customer.minutes)
            }
            .font(.headline)
            Group {
                ForEach(customer.projects) { project in
                    HStack {
                        Text(name(of: project))
                        Spacer()
                        HoursText(minutes: project.minutes)
                    }
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
                }
                if let amount = customer.amount {
                    HStack {
                        ShareLink("Share hours", item: sharedText)
                            .labelStyle(.titleOnly)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .frame(minHeight: 44)
                        Spacer()
                        AmountText(amount: amount, currency: customer.currency).font(.headline)
                    }
                } else {
                    Text("Not billable").font(.subheadline).foregroundStyle(Theme.secondary)
                }
            }
            .padding(.leading, 22)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}
