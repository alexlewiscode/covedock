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

@MainActor
@Test func boundedRecoveryAndManualRetry() async throws {
    let clock = ManualTime()
    var calls = 0
    let snapshot = try JSONDecoder().decode(Snapshot.self, from: Data("""
    {"version":{"major":1,"minor":0},"providerID":"clock","title":"Time",
     "value":"12:30","generatedAt":1,"expiresAt":4102444800}
    """.utf8))
    let session = ProviderSession(now: { clock.now }, sleep: clock.sleep, refresh: {
        calls += 1
        if calls == 1 || calls == 5 { return snapshot }
        throw SnapshotRequest.Failure.transport
    }, publish: { _ in }, disconnect: {})
    session.update(UUID(), visible: true)
    try await settle { session.lastSnapshot == snapshot }
    session.interrupted()
    for seconds in [1, 2, 4] {
        try await settle { clock.resume != nil }
        #expect(clock.deadline == clock.now + .seconds(seconds))
        #expect(session.unavailable && session.lastSnapshot == snapshot)
        session.changed()
        clock.advance(.seconds(seconds))
    }
    try await settle { session.requiresManualRetry }
    session.changed()
    #expect(calls == 4 && clock.resume == nil)
    session.retry()
    try await settle { !session.unavailable }
    #expect(calls == 5)
    session.interrupted()
    try await settle { clock.resume != nil }
    session.disable()
    clock.advance(.seconds(10))
    await Task.yield()
    #expect(calls == 5 && session.lastSnapshot == nil)
}

@MainActor
@Test func permissionDenialAndRevocationStayLocal() async {
    var prompts = 0
    var stops = 0
    let first = IntegrationPermission(owner: "Clock", purpose: "Read time") { stops += 1 }
    let second = IntegrationPermission(owner: "Other", purpose: "Show status") {
        Issue.record("Unrelated integration stopped")
    }
    second.reconcile(granted: true)
    for _ in 0..<4 {
        await first.requestFromUser { prompts += 1; return false }
    }
    #expect(prompts == 1 && first.status == .denied)
    first.reconcile(granted: true)
    first.reconcile(granted: false)
    await first.requestFromUser { prompts += 1; return true }
    #expect(first.status == .revoked && stops == 2 && prompts == 1)
    #expect(second.status == .granted)
}

@MainActor
@Test func actionsExpireWithTheirOriginatingSession() async throws {
    let id = ProviderID("clock")
    let snapshot = try JSONDecoder().decode(Snapshot.self, from: Data("""
    {"version":{"major":1,"minor":1},"providerID":"clock","title":"Time",
     "value":"12:30","generatedAt":1,"expiresAt":4102444800,"actionIDs":["open"]}
    """.utf8))
    var sent: [String] = []
    var published = 0
    let session = ProviderSession(refresh: { snapshot }, publish: { _ in published += 1 },
        dispatch: { sent.append($0); return true }, disconnect: {})
    #expect(session.content(for: id).value == "No data")
    let consumer = UUID()
    session.update(consumer, visible: true)
    try await settle { published == 1 }
    let old = session.content(for: id)
    #expect(old.perform("open"))
    #expect(!old.perform("remove"))
    #expect(!session.content(for: ProviderID("other")).perform("open"))
    session.remove(consumer)
    #expect(session.content(for: id).stale)
    session.update(consumer, visible: true)
    try await settle { published == 2 }
    #expect(!old.perform("open"))
    let current = session.content(for: id)
    #expect(current.perform("open"))
    session.disable()
    #expect(!current.perform("open"))
    #expect(sent == ["open", "open"])
}
