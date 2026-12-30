import SwiftUI
import SysslaCore

struct SettingsScreen: View {
    @Environment(AppModel.self) private var model
    @State private var repository = ""
    @State private var token = ""
    @State private var isConnecting = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("owner/name", text: $repository)
                    SecureField("Access token", text: $token)
                    Button("Connect", action: connect)
                        .disabled(isConnecting || repository.isEmpty || token.isEmpty)
                } header: {
                    Text("GitHub repository")
                } footer: {
                    Text(
                        """
                        Your hours are stored in a repository of your own. Make it private. \
                        Create a [fine-grained token](https://github.com/settings/personal-access-tokens/new) \
                        for only that repository, with read and write access to Contents.
                        """)
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                if let name = model.state.repository {
                    Section("Sync") {
                        LabeledContent("Repository", value: name)
                        LabeledContent("Last sync") {
                            if let date = model.state.lastSync {
                                Text(date, format: .dateTime)
                            } else {
                                Text("Never")
                            }
                        }
                        if model.state.hasUnsyncedChanges { Text("Some changes are only on this iPhone.") }
                        if case .failed(let message) = model.syncStatus {
                            Text(message).foregroundStyle(.red)
                        }
                        Button("Sync now") { model.syncSoon() }.disabled(model.syncStatus == .syncing)
                    }
                }
            }
            .navigationTitle("Settings")
            .onAppear { repository = model.state.repository ?? "" }
        }
    }

    private func connect() {
        isConnecting = true
        Task {
            defer { isConnecting = false }
            do {
                model.notice = try await model.connect(
                    repository: repository.trimmingCharacters(in: .whitespacesAndNewlines),
                    token: token.trimmingCharacters(in: .whitespacesAndNewlines))
                token = ""
            } catch {
                model.notice = error.localizedDescription
            }
        }
    }
}
