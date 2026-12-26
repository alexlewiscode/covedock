import AppKit
import CoveCore

@MainActor
final class MinuteDriver: NSObject {
    private var task: Task<Void, Never>?
    private let render: () -> Void

    init(render: @escaping () -> Void) {
        self.render = render
        super.init()
        for name in [NSNotification.Name.NSSystemTimeZoneDidChange, .NSSystemClockDidChange,
                     NSLocale.currentLocaleDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(refresh),
            name: NSWorkspace.didWakeNotification, object: nil)
        schedule()
    }

    @objc private func refresh() {
        render()
        schedule()
    }

    private func schedule() {
        task?.cancel()
        let now = Date()
        let delay = MinuteClock.next(after: now).timeIntervalSince(now)
        task = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            self?.refresh()
        }
    }

    isolated deinit { task?.cancel() }
}
