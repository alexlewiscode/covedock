import CoveCore
import AppKit
import CoveDockKit
import Foundation

/// One session per provider. A nil interval means event-only delivery.
@MainActor
package final class ProviderSession: NSObject {
    package typealias Instant = ContinuousClock.Instant
    private let center: NotificationCenter
    private let interval: Duration?
    private let now: () -> Instant
    private let sleep: (Instant) async throws -> Void
    private let refresh: () async throws -> Snapshot
    private let publish: (Snapshot) -> Void
    private let channel: ActionChannel?
    private let dispatch: (String) -> Bool
    private let disconnect: () -> Void
    private var consumers: [UUID: Bool] = [:]
    private var work: Task<Void, Never>?
    private var timer: Task<Void, Never>?
    private var generation = 0
    private var pending = false
    private var failures = 0
    private var retryAt: Instant?
    package private(set) var lastSnapshot: Snapshot?
    package private(set) var unavailable = false
    package var requiresManualRetry: Bool { unavailable && retryAt == nil && work == nil && !disabled }

    private var sleeping = false
    private var disabled = false
    private var visible: Bool { consumers.values.contains(true) }

    package init(interval: Duration? = nil,
                 center: NotificationCenter = NSWorkspace.shared.notificationCenter,
                 now: @escaping () -> Instant = { .now },
                 sleep: @escaping (Instant) async throws -> Void = { try await Task.sleep(until: $0) },
                 refresh: @escaping () async throws -> Snapshot,
                 publish: @escaping (Snapshot) -> Void,
                 channel: ActionChannel? = nil,
                 dispatch: @escaping (String) -> Bool = { _ in false },
                 disconnect: @escaping () -> Void) {
        self.center = center
        self.interval = interval.map { max(.seconds(1), $0) }
        self.now = now
        self.sleep = sleep
        self.refresh = refresh
        self.publish = publish
        self.channel = channel
        self.dispatch = dispatch
        self.disconnect = disconnect
        super.init()
        center.addObserver(self, selector: #selector(suspendSession), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(resumeSession), name: NSWorkspace.didWakeNotification, object: nil)
    }

    @objc private func suspendSession() {
        guard !sleeping, !disabled else { return }
        sleeping = true
        if visible { stop() }
    }

    @objc private func resumeSession() {
        guard sleeping else { return }
        sleeping = false
        changed()
    }

    package func update(_ id: UUID, visible: Bool) {
        guard !disabled else { return }
        let wasVisible = self.visible
        consumers[id] = visible
        reconcile(wasVisible)
    }

    package func remove(_ id: UUID) {
        let wasVisible = visible
        consumers[id] = nil
        reconcile(wasVisible)
    }

    private func reconcile(_ wasVisible: Bool) {
        guard visible != wasVisible else { return }
        if visible { changed() } else { stop() }
    }

    package func disable() {
        guard !disabled else { return }
        disabled = true
        center.removeObserver(self)
        consumers.removeAll()
        lastSnapshot = nil
        retryAt = nil
        stop()
    }

    private func stop() {
        channel?.cancel()
        generation += 1
        pending = false
        timer?.cancel()
        timer = nil
        work?.cancel()
        work = nil
        disconnect()
    }

    package func interrupted() {
        guard !disabled, visible, !sleeping, !unavailable else { return }
        channel?.cancel()
        generation += 1
        work?.cancel()
        work = nil
        timer?.cancel()
        timer = nil
        failed(SnapshotRequest.Failure.transport)
    }

    package func retry() {
        guard !disabled, visible, !sleeping, unavailable, work == nil else { return }
        failures = 0
        retryAt = now()
        changed()
    }

    private func schedule(_ deadline: Instant) {
        timer = Task { [weak self, sleep] in
            do { try await sleep(deadline) } catch { return }
            guard !Task.isCancelled else { return }
            self?.changed()
        }
    }

    private func failed(_ error: Error) {
        channel?.cancel()
        generation += 1
        pending = false
        unavailable = true
        failures += 1
        let cause = error as? SnapshotRequest.Failure
        if cause == .disabled { disable(); return }
        let transient = cause == .transport || cause == .timeout
        retryAt = transient && failures <= 3 ? now() + .seconds(1 << (failures - 1)) : nil
        if let retryAt { schedule(retryAt) }
        disconnect()
    }

    /// Call on provider events or wake. Collapse overlapping changes into one follow-up.
    package func changed() {
        guard !sleeping, !disabled, visible else { return }
        if unavailable {
            guard let retryAt else { return }
            if retryAt > now() {
                if timer == nil { schedule(retryAt) }
                return
            }
        }
        timer?.cancel()
        timer = nil
        guard work == nil else { pending = true; return }
        let token = generation
        work = Task { [weak self, refresh] in
            guard !Task.isCancelled else { return }
            let value: Snapshot?
            do { value = try await refresh() }
            catch is CancellationError { value = nil }
            catch {
                guard let self, token == self.generation, !Task.isCancelled else { return }
                self.work = nil
                self.failed(error)
                return
            }
            guard let self, token == self.generation, !Task.isCancelled else { return }
            if let value {
                self.failures = 0
                self.unavailable = false
                self.retryAt = nil
                self.lastSnapshot = value
                self.publish(value)
            }
            guard token == self.generation else { return }
            self.work = nil
            if self.pending {
                self.pending = false
                self.changed()
            } else if let interval = self.interval {
                self.schedule(self.now() + interval)
            }
        }
    }

    isolated deinit {
        work?.cancel()
        timer?.cancel()
        channel?.cancel()
        if visible { disconnect() }
    }
}

extension ProviderSession {
    package func content(for provider: ProviderID) -> WidgetContent {
        guard let snapshot = lastSnapshot, snapshot.providerID == provider.bundleIdentifier else {
            return WidgetContent(title: provider.bundleIdentifier)
        }
        let token = generation
        let stale = unavailable || !visible || sleeping || !snapshot.isFresh(at: Int64(Date().timeIntervalSince1970))
        return WidgetContent(title: snapshot.title, value: snapshot.value, stale: stale,
                             actions: snapshot.actionIDs) { [weak self] action in
            guard let self, self.generation == token, self.visible, !self.disabled,
                  !self.sleeping, !self.unavailable, self.lastSnapshot == snapshot,
                  snapshot.isFresh(at: Int64(Date().timeIntervalSince1970)) else { return false }
            return self.channel?.send(action) ?? self.dispatch(action)
        }
    }
}
