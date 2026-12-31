import Foundation
import Testing

@testable import SysslaCore

@Suite struct StateTests {
    @Test func startingANewTimerSavesTheRunningOne() {
        var state = AppState()
        let start = date("2025-11-10T08:00:00Z")
        state.startTimer(customerId: "a", projectId: nil, note: nil, at: start)
        state.startTimer(customerId: "b", projectId: nil, note: nil, at: start.addingTimeInterval(1800))
        #expect(state.records.entries.map(\.customerId) == ["a"])
        #expect(state.records.entries.map(\.billableMinutes) == [30])
        #expect(state.activeTimer?.customerId == "b")
    }
}

@MainActor @Suite struct AmountLockTests {
    @Test func opensOnlyWhenConfirmed() async {
        var answer = false
        let lock = AmountLock { answer }
        await lock.unlock()
        #expect(!lock.isUnlocked)
        answer = true
        await lock.unlock()
        #expect(lock.isUnlocked)
        lock.lock()
        #expect(!lock.isUnlocked)
    }

    @Test func becomingInactiveLocksExceptWhileAsking() async {
        var becomeInactive: (() -> Void)?
        let lock = AmountLock {
            becomeInactive?()
            return true
        }
        becomeInactive = { lock.lockUnlessAsking() }
        await lock.unlock()
        #expect(lock.isUnlocked)
        lock.lockUnlessAsking()
        #expect(!lock.isUnlocked)
    }

    @Test func staysLockedWhenLockedWhileAsking() async {
        var lockAgain: (() -> Void)?
        let lock = AmountLock {
            lockAgain?()
            return true
        }
        lockAgain = { lock.lock() }
        await lock.unlock()
        #expect(!lock.isUnlocked)
    }
}
