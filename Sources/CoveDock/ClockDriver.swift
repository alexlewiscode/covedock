import CoveCore
import CoveDockKit
import CoveRuntime
import ExtensionFoundation
import ExtensionKit
import SwiftUI

struct ExtensionBrowser: NSViewControllerRepresentable {
    func makeNSViewController(context: Context) -> EXAppExtensionBrowserViewController {
        EXAppExtensionBrowserViewController()
    }

    func updateNSViewController(_ controller: EXAppExtensionBrowserViewController, context: Context) {}
}

@MainActor
final class ClockDriver {
    private enum DiscoveryError: Error { case duplicate, missing }
    private var minute: MinuteDriver?
    private var request: Task<Void, Never>?
    private let render: () -> Void
    private(set) var instant: Date?
    private(set) var value = "Connecting…"

    init(render: @escaping () -> Void) {
        self.render = render
        refresh()
    }

    func refresh() {
        request?.cancel()
        request = Task { [weak self] in
            do {
                let sample = try await Self.read()
                guard let self, !Task.isCancelled else { return }
                self.instant = Date(timeIntervalSince1970: Double(sample.generatedAt))
                self.value = sample.value
                if self.minute == nil {
                    self.minute = MinuteDriver { [weak self] in self?.refresh() }
                }
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.minute = nil
                self.instant = nil
                switch error {
                case DiscoveryError.duplicate: self.value = "Multiple Clocks"
                case DiscoveryError.missing: self.value = "Check Settings"
                default: self.value = "Unavailable"
                }
            }
            self?.render()
        }
    }

    private static func read() async throws -> Snapshot {
        let name = "dev.covedock.clock.extension"
        let monitor = try await AppExtensionPoint.Monitor(appExtensionPoint: .widget)
        let matches = monitor.identities.filter { $0.bundleIdentifier == name }
        guard let identity = matches.first else { throw DiscoveryError.missing }
        guard matches.count == 1 else { throw DiscoveryError.duplicate }
        try Task.checkCancellation()
        let child = try await AppExtensionProcess(configuration: .init(appExtensionIdentity: identity) { @Sendable in })
        defer { child.invalidate() }
        try Task.checkCancellation()
        let id = ProviderID(name)
        var layout = CoveCore.Layout()
        layout.setVisibility(.visible, for: name)
        let result = try await ProviderCatalog(installed: [id]).snapshot(for: id, layout: layout, allowedActions: []) {
            try child.makeXPCConnection()
        }
        return result
    }

    isolated deinit { request?.cancel() }
}
