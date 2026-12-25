import AppKit
import SwiftUI

@main
struct ClockProvider: App {
    var body: some Scene {
        Window("CoveDock · Clock provider", id: "clock") {
            Label("Enable Clock in the discovery host, then refresh discovery.", systemImage: "clock")
                .padding(32)
                .task {
                    if CommandLine.arguments.contains("--probe") { NSApp.terminate(nil) }
                }
        }
    }
}
