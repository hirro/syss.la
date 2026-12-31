import Observation

/// Decides whether rates and amounts may be shown. They start hidden, are shown after Face ID,
/// Touch ID or the passcode, and are hidden again when the app leaves the screen.
@MainActor @Observable
public final class AmountLock {
    public private(set) var isUnlocked = false
    @ObservationIgnored private let authenticate: () async -> Bool
    @ObservationIgnored private var isAuthenticating = false
    /// Goes up with every lock, so that an answer to an older question no longer counts.
    @ObservationIgnored private var generation = 0

    public init(authenticate: @escaping () async -> Bool) {
        self.authenticate = authenticate
    }

    public func unlock() async {
        guard !isUnlocked, !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }
        let asked = generation
        let confirmed = await authenticate()
        if confirmed, asked == generation { isUnlocked = true }
    }

    /// For when the app becomes inactive, such as in the app switcher. The question for Face ID
    /// makes it inactive too, and must not lock.
    public func lockUnlessAsking() {
        if !isAuthenticating { lock() }
    }

    public func lock() {
        generation += 1
        isUnlocked = false
    }
}
