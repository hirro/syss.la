import SwiftUI
import SysslaCore

struct CustomersScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AmountLock.self) private var amounts
    @State private var edited: Customer?

    var body: some View {
        let archived = model.state.records.customers.filter(\.isArchived)
        NavigationStack {
            List {
                ForEach(model.state.activeCustomers, content: row)
                if !archived.isEmpty {
                    Section("Archived") { ForEach(archived, content: row) }
                }
            }
            .overlay {
                if model.state.records.customers.isEmpty {
                    ContentUnavailableView("No customers", systemImage: "person.2")
                }
            }
            .navigationTitle("Customers")
            .onDisappear { amounts.lock() }
            .toolbar {
                AmountLockButton()
                Button("Add customer", systemImage: "plus") { edited = Customer(name: "") }
            }
            .sheet(item: $edited) { CustomerEditor(customer: $0) }
        }
    }

    private func row(_ customer: Customer) -> some View {
        Button { edited = customer } label: {
            HStack {
                Text(customer.name)
                Spacer()
                if let rate = customer.rate {
                    AmountText(amount: rate, currency: customer.currencyCode, suffix: "/h")
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(.rect)
        }
        .foregroundStyle(.primary)
    }
}

private struct CustomerEditor: View {
    @State var customer: Customer
    /// Projects that were added or changed here and are not saved yet.
    @State private var changedProjects: [Project] = []
    @State private var newProject = ""
    @Environment(AppModel.self) private var model
    @Environment(AmountLock.self) private var amounts
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    private var projects: [Project] {
        var projects = model.state.records.projects.filter { $0.customerId == customer.id }
        for project in changedProjects { projects.upsert(project) }
        return projects
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $customer.name)
                    LabeledContent("Hourly rate") {
                        if amounts.isUnlocked, scenePhase == .active {
                            TextField("None", value: $customer.rate, format: .number)
                                .keyboardType(.decimalPad)
                        } else {
                            Button("Show rate") { Task { await amounts.unlock() } }
                        }
                    }
                    LabeledContent("Currency") {
                        TextField(Customer.defaultCurrency, text: text(\.currency))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                    }
                    LabeledContent("VAT %") {
                        TextField("None", value: $customer.vat, format: .number)
                            .keyboardType(.decimalPad)
                    }
                }
                .multilineTextAlignment(.trailing)
                Section("Projects") {
                    ForEach(projects) { project in
                        Toggle(project.name, isOn: isActive(project))
                    }
                    HStack {
                        TextField("New project", text: $newProject).onSubmit(addProject)
                        Button("Add", action: addProject).disabled(newProject.trimmedOrNil == nil)
                    }
                }
                Section("Invoicing") {
                    TextField("Invoice reference", text: text(\.invoiceRef))
                    TextField("Cost place", text: text(\.costPlace))
                    TextField("Billing address", text: text(\.billingAddress), axis: .vertical)
                    TextField("Notes", text: text(\.notes), axis: .vertical)
                }
                Section {
                    Toggle("Archived", isOn: Binding { customer.isArchived } set: { customer.archived = $0 })
                } footer: {
                    Text("Archived customers and switched-off projects keep their hours but can't be picked.")
                }
            }
            .navigationTitle("Customer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(customer.name.trimmedOrNil == nil)
                }
            }
        }
    }

    private func text(_ field: WritableKeyPath<Customer, String?>) -> Binding<String> {
        Binding { customer[keyPath: field] ?? "" } set: { customer[keyPath: field] = $0.isEmpty ? nil : $0 }
    }

    private func isActive(_ project: Project) -> Binding<Bool> {
        Binding { !project.isArchived } set: {
            var project = project
            project.archived = !$0
            changedProjects.upsert(project)
        }
    }

    private func addProject() {
        guard let name = newProject.trimmedOrNil else { return }
        changedProjects.append(Project(customerId: customer.id, name: name))
        newProject = ""
    }

    private func save() {
        addProject()
        model.update { state in
            state.records.customers.upsert(customer)
            for project in changedProjects { state.records.projects.upsert(project) }
        }
        dismiss()
    }
}
