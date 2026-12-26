import AppKit
import CoveDockKit
import CoveRuntime
import Foundation
import Testing

@MainActor
private final class ManualTime {
    var now = ContinuousClock.now
    var deadline: ContinuousClock.Instant?
    var resume: CheckedContinuation<Void, Never>?

    func sleep(until target: ContinuousClock.Instant) async {
        deadline = target
        await withCheckedContinuation { resume = $0 }
    }

    func advance(_ amount: Duration) {
        now += amount
        if let deadline, deadline <= now {
            self.deadline = nil
            let waiter = resume
            resume = nil
            waiter?.resume()
        }
    }
}

@MainActor
private func settle(_ condition: () -> Bool) async throws {
    let end = ContinuousClock.now + .seconds(2)
    while !condition() && ContinuousClock.now < end { await Task.yield() }
    try #require(condition())
}

@MainActor
@Test func coalescesConsumersAndMissedTicks() async throws {
    let clock = ManualTime()
    var calls = 0
    var stops = 0
    let session = ProviderSession(interval: .seconds(60), now: { clock.now }, sleep: clock.sleep,
        refresh: { calls += 1; throw CancellationError() },
        publish: { _ in Issue.record("Unexpected publish") }, disconnect: { stops += 1 })
    let first = UUID(), second = UUID()
    session.update(first, visible: true)
    session.update(second, visible: true)
    try await settle { clock.deadline != nil }
    session.remove(first)
    #expect(stops == 0 && calls == 1)
    clock.advance(.seconds(3600))
    try await settle { clock.deadline != nil }
    #expect(calls == 2 && clock.deadline == clock.now + .seconds(60))
    session.update(second, visible: false)
    clock.advance(.seconds(3600))
    session.changed()
    await Task.yield()
    #expect(stops == 1 && calls == 2)
    session.update(second, visible: true)
    try await settle { clock.deadline != nil }
    session.disable()
    session.update(first, visible: true)
    session.changed()
    clock.advance(.seconds(3600))
    await Task.yield()
    #expect(stops == 2 && calls == 3)
}

@MainActor
@Test func eventOnlySessionCancelsPendingWork() async throws {
    var calls = 0
    var cancelled = false
    let session = ProviderSession(sleep: { _ in Issue.record("Unexpected timer") },
        refresh: {
            calls += 1
            do { try await Task.sleep(for: .seconds(30)) }
            catch { cancelled = true; throw error }
            throw CancellationError()
        }, publish: { _ in Issue.record("Unexpected publish") }, disconnect: {})
    session.update(UUID(), visible: true)
    try await settle { calls == 1 }
    for _ in 0..<20 { session.changed() }
    session.disable()
    try await settle { cancelled }
    #expect(calls == 1)
}

@MainActor
@Test func burstsCoalesceAndLateSuccessIsDiscarded() async throws {
    let clock = ManualTime()
    var calls = 0
    var publications = 0
    var completions = 0
    let session = ProviderSession(refresh: {
        calls += 1
        await clock.sleep(until: clock.now + .seconds(1))
        completions += 1
        return try JSONDecoder().decode(Snapshot.self, from: Data("""
        {"version":{"major":1,"minor":0},"providerID":"clock","title":"Time",
         "value":"12:30","generatedAt":1,"expiresAt":4102444800}
        """.utf8))
    }, publish: { _ in publications += 1 }, disconnect: {})
    session.update(UUID(), visible: true)
    try await settle { clock.resume != nil }
    for _ in 0..<20 { session.changed() }
    clock.advance(.seconds(1))
    try await settle { clock.resume != nil }
    #expect(calls == 2 && publications == 1)
    session.disable()
    clock.advance(.seconds(1))
    try await settle { completions == 2 }
    #expect(publications == 1 && calls == 2)
}

@MainActor
@Test func workspaceWakeReconcilesOnce() async throws {
    let center = NotificationCenter()
    var requests = 0
    var stops = 0
    let session = ProviderSession(center: center, refresh: {
        requests += 1
        throw CancellationError()
    }, publish: { _ in }, disconnect: { stops += 1 })
    session.update(UUID(), visible: true)
    try await settle { requests == 1 }
    center.post(name: NSWorkspace.willSleepNotification, object: nil)
    session.changed()
    #expect(stops == 1)
    center.post(name: NSWorkspace.didWakeNotification, object: nil)
    center.post(name: NSWorkspace.didWakeNotification, object: nil)
    try await settle { requests == 2 }
    session.disable()
    center.post(name: NSWorkspace.willSleepNotification, object: nil)
    center.post(name: NSWorkspace.didWakeNotification, object: nil)
    await Task.yield()
    #expect(requests == 2 && stops == 2)
}
