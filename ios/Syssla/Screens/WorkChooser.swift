import SwiftUI
import SysslaCore

/// Chooses a project, or a customer that has none, and closes.
struct WorkChooser: View {
    /// The current choice. Without one, choosing starts a timer.
    var selected: Work?
    let choose: (Work) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var edited: Customer?

    private struct Group: Identifiable {
        var customer: Customer
        var projects: [Project]
        var hasNoProjects: Bool
        var id: String { customer.id }
    }

    private var groups: [Group] {
        model.state.activeCustomers.compactMap { customer in
            let projects = model.state.activeProjects(of: customer.id)
            let found = projects.filter { matches(customer.name + " " + $0.name) }
            let isFound = projects.isEmpty && matches(customer.name)
            guard isFound || !found.isEmpty else { return nil }
            return Group(customer: customer, projects: found, hasNoProjects: projects.isEmpty)
        }
    }

    private func matches(_ text: String) -> Bool {
        search.trimmedOrNil.map { text.localizedStandardContains($0) } ?? true
    }

    var body: some View {
        let groups = groups
        List {
            ForEach(groups) { group in
                Section {
                    ForEach(group.projects) { project in
                        row(project.name, Work(customerId: group.id, projectId: project.id))
                    }
                    if group.hasNoProjects { row("No project", Work(customerId: group.id)) }
                } header: {
                    Text(group.customer.name).font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.secondary).textCase(nil)
                }
            }
            Section {
                newProjectButton
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.text)
            } header: {
                if groups.isEmpty, search.trimmedOrNil != nil {
                    Text("No project matches that. Add it below.").font(.callout)
                        .foregroundStyle(Theme.secondary).textCase(nil)
                }
            }
            .listRowBackground(Theme.raised)
        }
        .cards()
        .searchable(
            text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Find a project")
        .navigationTitle("Choose project")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $edited) { customer in
            NavigationStack { CustomerScreen(customer: customer, isSheet: true) }
        }
    }

    /// Projects belong to a customer, so this opens one.
    @ViewBuilder private var newProjectButton: some View {
        let customers = model.state.activeCustomers
        if customers.isEmpty {
            Button("New customer", systemImage: "plus") { edited = Customer(name: "") }
        } else {
            Menu {
                ForEach(customers) { customer in
                    Button(customer.name) { edited = customer }
                }
                Divider()
                Button("New customer", systemImage: "plus") { edited = Customer(name: "") }
            } label: {
                Label("New project", systemImage: "plus")
            }
        }
    }

    private func row(_ name: String, _ work: Work) -> some View {
        Button {
            choose(work)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Dot(color: model.state.color(of: work.customerId))
                Text(name).fontWeight(.semibold)
                Spacer()
                if selected == nil {
                    Image(systemName: "play.fill").font(.footnote).foregroundStyle(Theme.accent)
                } else if selected == work {
                    Image(systemName: "checkmark").foregroundStyle(Theme.accent)
                }
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .listRowBackground(Theme.card)
    }
}
