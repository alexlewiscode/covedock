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
    private let disconnect: () -> Void
    private var consumers: [UUID: Bool] = [:]
    private var work: Task<Void, Never>?
    private var timer: Task<Void, Never>?
    private var generation = 0
    private var pending = false
    private var sleeping = false
    private var disabled = false
    private var visible: Bool { consumers.values.contains(true) }

    package init(interval: Duration? = nil,
                 center: NotificationCenter = NSWorkspace.shared.notificationCenter,
                 now: @escaping () -> Instant = { .now },
                 sleep: @escaping (Instant) async throws -> Void = { try await Task.sleep(until: $0) },
                 refresh: @escaping () async throws -> Snapshot,
                 publish: @escaping (Snapshot) -> Void,
                 disconnect: @escaping () -> Void) {
        self.center = center
        self.interval = interval.map { max(.seconds(1), $0) }
        self.now = now
        self.sleep = sleep
        self.refresh = refresh
        self.publish = publish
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
        stop()
    }

    private func stop() {
        generation += 1
        pending = false
        timer?.cancel()
        timer = nil
        work?.cancel()
        work = nil
        disconnect()
    }

    /// Call on provider events or wake. Collapse overlapping changes into one follow-up.
    package func changed() {
        guard !sleeping, !disabled, visible else { return }
        timer?.cancel()
        timer = nil
        guard work == nil else { pending = true; return }
        let token = generation
        work = Task { [weak self, refresh] in
            guard !Task.isCancelled else { return }
            let value = try? await refresh()
            guard let self, token == self.generation, !Task.isCancelled else { return }
            if let value { self.publish(value) }
            guard token == self.generation else { return }
            self.work = nil
            if self.pending {
                self.pending = false
                self.changed()
            } else if let interval = self.interval {
                let deadline = self.now() + interval
                self.timer = Task { [weak self, sleep = self.sleep] in
                    do { try await sleep(deadline) } catch { return }
                    guard !Task.isCancelled else { return }
                    self?.changed()
                }
            }
        }
    }

    isolated deinit {
        work?.cancel()
        timer?.cancel()
        if visible { disconnect() }
    }
}
