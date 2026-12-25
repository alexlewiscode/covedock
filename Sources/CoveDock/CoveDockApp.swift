import AppKit
import CoveCore
import CoveDesign
import CoveRuntime
import SwiftUI

@main
struct CoveDockApp: App {
    private let state = ProviderCatalog(installed: []).state(enabled: [])

    var body: some Scene {
        Window("CoveDock", id: "dock") {
            DockSurface(state: state)
                .task {
                    guard CommandLine.arguments.contains("--smoke-test") else { return }
                    guard state.enabledIDs.isEmpty else { exit(1) }
                    print("CoveDock mounted with zero enabled providers")
                    NSApp.terminate(nil)
                }
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
    }
}
