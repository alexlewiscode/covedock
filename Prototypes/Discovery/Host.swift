import AppKit
import ExtensionFoundation
import ExtensionKit
import SwiftUI

extension AppExtensionPoint {
    @Definition
    static var widget: AppExtensionPoint {
        Name("widget")
        Scope(restriction: .none)
        UserInterface(false)
    }
}

struct Browser: NSViewControllerRepresentable {
    func makeNSViewController(context: Context) -> EXAppExtensionBrowserViewController {
        EXAppExtensionBrowserViewController()
    }

    func updateNSViewController(_ controller: EXAppExtensionBrowserViewController, context: Context) {}
}

@main
struct DiscoveryHost: App {
    @State private var status = "Checking providers…"
    @State private var revision = 0

    var body: some Scene {
        Window("CoveDock · Extension discovery", id: "discovery") {
            VStack(alignment: .leading, spacing: 16) {
                Text(AppExtensionPoint.widget.id).font(.headline)
                Browser().frame(minWidth: 480, minHeight: 240)
                Text(status).textSelection(.enabled)
                Button("Refresh discovery") { revision += 1 }
            }
            .padding(24)
            .task(id: revision) {
                do {
                    let monitor = try await AppExtensionPoint.Monitor(appExtensionPoint: .widget)
                    guard !Task.isCancelled else { return }
                    let ids = monitor.identities.map(\.bundleIdentifier).sorted()
                    status = ids.isEmpty ? "No enabled providers" : ids.joined(separator: "\n")
                } catch {
                    status = "Discovery failed: \(error)"
                }
                if CommandLine.arguments.contains("--probe") {
                    print(status)
                    NSApp.terminate(nil)
                }
            }
        }
    }
}
