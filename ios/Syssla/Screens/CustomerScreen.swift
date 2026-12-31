import SwiftUI
import SysslaCore

struct CustomerScreen: View {
    private let original: Customer
    private let isSheet: Bool
    @State private var customer: Customer
    // Numbers are kept as typed. A number field would only pass them on when it loses focus, so
    // tapping Save right after typing would lose them.
    @State private var rate: String
    @State private var vat: String
    @State private var projects: [Project] = []
    @State private var savedProjects: [Project] = []
    @Environment(AppModel.self) private var model
    @Environment(AmountLock.self) private var amounts
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(customer: Customer, isSheet: Bool = false) {
        original = customer
        self.isSheet = isSheet
        _customer = State(initialValue: customer)
        _rate = State(initialValue: customer.rate?.typed ?? "")
        _vat = State(initialValue: customer.vat?.typed ?? "")
    }

    /// The customer with everything that was typed, or nil when something is wrong or missing.
    private var result: Customer? {
        var result = customer
        guard let name = customer.name.trimmedOrNil else { return nil }
        result.name = name
        if let text = rate.trimmedOrNil {
            guard let number = Double(typed: text), number >= 0 else { return nil }
            result.rate = number
        } else {
            result.rate = nil
        }
        if let text = vat.trimmedOrNil {
            guard let number = Double(typed: text), number >= 0 else { return nil }
            result.vat = number
        } else {
            result.vat = nil
        }
        return result
    }

    private var hasChanges: Bool { result != original || projects != savedProjects }

    /// A rate that was never saved is not a secret yet, so it can be typed right away.
    private var showsRate: Bool {
        scenePhase == .active && (amounts.isUnlocked || original.rate == nil)
    }

    var body: some View {
        List {
            Section {
                field("Name", text: $customer.name)
                LabeledContent("Rate per hour") {
                    HStack(spacing: 14) {
                        if showsRate {
                            TextField("Rate per hour", text: $rate, prompt: Text("None"))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .foregroundStyle(Theme.text)
                            Text(customer.currencyCode)
                        } else {
                            Text(AmountText.hidden).foregroundStyle(Theme.text)
                                .accessibilityLabel("Rate hidden")
                        }
                        if original.rate != nil { AmountLockButton().buttonStyle(.borderless) }
                    }
                }
                .frame(minHeight: 44)
            } footer: {
                Text("Leave the rate empty if the time isn’t billable.").font(.subheadline)
                    .foregroundStyle(Theme.secondary)
            }
            .listRowBackground(Theme.card)

            Section {
                ForEach($projects) { $project in
                    HStack {
                        TextField("Project name", text: $project.name)
                            .foregroundStyle(project.isArchived ? Theme.secondary : Theme.text)
                        if project.isArchived { Text("Archived").foregroundStyle(Theme.secondary) }
                    }
                    .frame(minHeight: 44)
                    .swipeActions {
                        Button(project.isArchived ? "Restore" : "Archive") {
                            project.archived = !project.isArchived
                        }
                    }
                }
                Button("Add project") {
                    projects.append(Project(customerId: customer.id, name: ""))
                }
                .fontWeight(.semibold)
                .foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
            } header: {
                header("Projects")
            } footer: {
                if !projects.isEmpty {
                    Text("Swipe a project to the left to archive it. Its hours stay.").font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                }
            }
            .listRowBackground(Theme.card)

            Section {
                field("Your reference", text: optional(\.invoiceRef))
                field("Cost centre", text: optional(\.costPlace))
                LabeledContent("VAT") {
                    HStack(spacing: 6) {
                        TextField("VAT", text: $vat, prompt: Text("None"))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(Theme.text)
                        Text("%")
                    }
                }
                .frame(minHeight: 44)
            } header: {
                header("On the invoice")
            }
            .listRowBackground(Theme.card)

            if model.state.records.customers.contains(where: { $0.id == original.id }) {
                Section {
                    Button(customer.isArchived ? "Restore customer" : "Archive customer") {
                        customer.archived = !customer.isArchived
                        save()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .disabled(result == nil)
                }
                .listRowBackground(Theme.card)
            }
        }
        .cards()
        .navigationTitle(original.name.isEmpty ? "New customer" : original.name)
        .navigationBarTitleDisplayMode(.inline)
        // Going back must not drop changes without a word.
        .navigationBarBackButtonHidden(hasChanges)
        .interactiveDismissDisabled(hasChanges)
        .toolbar {
            if isSheet || hasChanges {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save).disabled(result == nil || !hasChanges)
            }
        }
        .onAppear {
            guard savedProjects.isEmpty, projects.isEmpty else { return }
            savedProjects = model.state.records.projects
                .filter { $0.customerId == original.id }
                .sorted {
                    ($0.isArchived ? 1 : 0, $0.name.lowercased()) < ($1.isArchived ? 1 : 0, $1.name.lowercased())
                }
            projects = savedProjects
        }
        .onDisappear { amounts.lock() }
    }

    private func save() {
        guard let result else { return }
        model.update { state in
            state.records.customers.upsert(result)
            for var project in projects where !savedProjects.contains(project) {
                // An emptied name is not saved, so a project never loses its name.
                guard let name = project.name.trimmedOrNil else { continue }
                project.name = name
                state.records.projects.upsert(project)
            }
        }
        dismiss()
    }

    private func header(_ title: String) -> some View {
        Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.secondary).textCase(nil)
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        LabeledContent(title) {
            TextField(title, text: text, prompt: Text(""))
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Theme.text)
        }
        .frame(minHeight: 44)
    }

    private func optional(_ field: WritableKeyPath<Customer, String?>) -> Binding<String> {
        Binding { customer[keyPath: field] ?? "" } set: { customer[keyPath: field] = $0.isEmpty ? nil : $0 }
    }
}
