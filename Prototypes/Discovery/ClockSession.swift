import AppKit
import ExtensionFoundation
import Observation

@MainActor @Observable
final class ClockSession {
    private let panel = LivePanel()
    private var process: AppExtensionProcess?
    private var connection: NSXPCConnection?
    private var zoneChanges: Task<Void, Never>?
    private var timer: Task<Void, Never>?
    private var deadline: Task<Void, Never>?
    private var generation = 0
    private var pending = false
    private var last: Date?
    private(set) var status = "Disabled"
    private(set) var launches = 0
    private(set) var requests = 0
    private(set) var replies = 0
    private(set) var rejected = 0
    private(set) var callbacks = 0
    var visible: Bool { panel.isVisible }
    var connected: Bool { connection != nil }

    func start(_ identity: AppExtensionIdentity, interval: Duration) async {
        stop()
        let token = generation
        status = "Connecting…"
        launches += 1
        do {
            let config = AppExtensionProcess.Configuration(appExtensionIdentity: identity) { @Sendable [weak self] in
                Task { @MainActor [weak self] in self?.lost(token) }
            }
            let child = try await AppExtensionProcess(configuration: config)
            guard token == generation else { child.invalidate(); return }
            process = child
            let link = try child.makeXPCConnection()
            link.remoteObjectInterface = NSXPCInterface(with: ClockWire.self)
            let interrupted: @Sendable () -> Void = { [weak self] in
                Task { @MainActor in self?.lost(token) }
            }
            link.interruptionHandler = interrupted
            link.invalidationHandler = interrupted
            connection = link
            link.resume()
            request()
            zoneChanges = Task { [weak self] in
                for await _ in NotificationCenter.default.notifications(named: .NSSystemTimeZoneDidChange) {
                    guard !Task.isCancelled, let self, token == self.generation else { return }
                    self.request()
                }
            }
            timer = Task { [weak self] in
                while !Task.isCancelled {
                    let delay: Duration = interval == .seconds(60)
                        ? .seconds(60 - Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 60))
                        : interval
                    do { try await Task.sleep(for: delay) } catch { return }
                    guard let self, token == self.generation else { return }
                    if self.pending { continue }
                    self.request()
                }
            }
        } catch {
            guard token == generation else { return }
            lost(token)
            status = "Launch failed: \(error)"
        }
    }

    func request(_ sample: Int32 = 0) {
        guard let connection, !pending else { return }
        let token = generation
        let proxy = connection.remoteObjectProxyWithErrorHandler { @Sendable [weak self] _ in
            Task { @MainActor in self?.lost(token) }
        }
        guard let clock = proxy as? ClockWire else { lost(token); return }
        pending = true
        requests += 1
        deadline = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            guard let self, self.pending, token == self.generation else { return }
            self.lost(token)
        }
        clock.snapshot(sample) { [weak self] seconds, pid in
            Task { @MainActor in
                guard let self else { return }
                self.callbacks += 1
                guard self.generation == token else { return }
                self.deadline?.cancel()
                self.deadline = nil
                self.pending = false
                guard let date = ClockStamp.decode(seconds), pid != getpid() else {
                    self.rejected += 1
                    self.status = "Invalid timestamp"
                    self.panel.show(self.last, stale: true)
                    return
                }
                self.replies += 1
                self.last = date
                self.status = "Host \(getpid()) · Clock \(pid) · \(date.formatted())"
                print(self.status)
                self.panel.show(date, stale: false)
            }
        }
    }

    func interrupt() { process?.invalidate() }

    private func lost(_ token: Int) {
        guard generation == token else { return }
        let previous = last
        stop()
        status = "Unavailable"
        panel.show(previous, stale: true)
    }

    func stop() {
        generation += 1
        deadline?.cancel()
        deadline = nil
        zoneChanges?.cancel()
        zoneChanges = nil
        timer?.cancel()
        timer = nil
        connection?.interruptionHandler = nil
        connection?.invalidationHandler = nil
        connection?.invalidate()
        connection = nil
        process?.invalidate()
        process = nil
        pending = false
        last = nil
        panel.hide()
        status = "Disabled"
    }
}
