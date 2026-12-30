import LocalAuthentication
import SwiftUI
import SysslaCore

/// Asks the person holding the iPhone to prove that it is theirs.
enum DeviceOwner {
    enum Answer: Sendable {
        case confirmed
        case cancelled
        case unavailable(String)
    }

    /// Uses Face ID or Touch ID, and the passcode when that fails or is not set up.
    nonisolated static func confirm() async -> Answer {
        do {
            let confirmed = try await LAContext().evaluatePolicy(
                .deviceOwnerAuthentication, localizedReason: "Show rates and amounts")
            return confirmed ? .confirmed : .cancelled
        } catch LAError.passcodeNotSet {
            return .unavailable("Set a passcode on this iPhone to show rates and amounts.")
        } catch {
            return .cancelled
        }
    }
}

/// Money, as a fixed number of dots until it is unlocked. Every rate and amount goes through here.
struct AmountText: View {
    let amount: Double
    let currency: String
    var suffix = ""
    @Environment(AmountLock.self) private var amounts
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        // The app switcher takes its picture while the app is inactive.
        if amounts.isUnlocked, scenePhase == .active {
            Text(amount.formatted(.currency(code: currency)) + suffix)
        } else {
            Text("••••••").accessibilityLabel("Hidden amount")
        }
    }
}

struct AmountLockButton: View {
    @Environment(AmountLock.self) private var amounts

    var body: some View {
        if amounts.isUnlocked {
            Button("Hide amounts", systemImage: "eye.slash") { amounts.lock() }
        } else {
            Button("Show amounts", systemImage: "eye") { Task { await amounts.unlock() } }
        }
    }
}
