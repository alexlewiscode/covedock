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
    @State private var monitor: AppExtensionPoint.Monitor?
    @State private var session = ClockSession()
    @State private var managing = false
    @State private var failure: String?
    @AppStorage("showClock") private var enabled = false

    private var clocks: [AppExtensionIdentity] {
        return monitor?.identities.filter { $0.bundleIdentifier == "dev.covedock.prototype.clock.extension" } ?? []
    }

    private var provider: AppExtensionIdentity? {
        let matches = clocks
        return matches.count == 1 ? matches.first : nil
    }

    var body: some Scene {
        Window("CoveDock · Extension discovery", id: "discovery") {
            VStack(alignment: .leading, spacing: 16) {
                Text(AppExtensionPoint.widget.id).font(.headline)
                Button("Manage extensions…") { managing = true }
                    .sheet(isPresented: $managing) {
                        VStack {
                            Browser().frame(minWidth: 480, minHeight: 240)
                            Button("Done") { managing = false }
                        }.padding()
                    }
                Text(failure ?? (clocks.count > 1 ? "Duplicate clock registrations" : provider?.bundleIdentifier ?? "No enabled providers"))
                Toggle("Show clock", isOn: $enabled).disabled(provider == nil && !enabled)
                Text(session.status).textSelection(.enabled)
                HStack {
                    Button("Now") { session.request() }
                    Button("Test +1 hour") { session.request(1) }
                    Button("Invalid sample") { session.request(2) }
                    Button("Interrupt") { session.interrupt() }
                }.disabled(!session.connected)
            }
            .padding(24)
            .task {
                do {
                    monitor = try await AppExtensionPoint.Monitor(appExtensionPoint: .widget)
                    let args = CommandLine.arguments
                    if args.contains("--removal-check") {
                        await checkRemoval()
                    } else if args.contains("--reinstall-check") {
                        await checkReinstall()
                    } else if args.contains("--probe") {
                        print(provider?.bundleIdentifier ?? "No enabled providers")
                        NSApp.terminate(nil)
                    } else if args.contains("--exercise") || args.contains("--restart-check") {
                        await exercise(restart: args.contains("--restart-check"))
                    }
                } catch {
                    failure = "Discovery failed: \(error)"
                    if CommandLine.arguments.count > 1 { print(error); exit(1) }
                }
            }
            .task(id: enabled ? provider?.id : nil) {
                guard !CommandLine.arguments.contains("--reinstall-check"),
                      !CommandLine.arguments.contains("--removal-check"),
                      !CommandLine.arguments.contains("--exercise"),
                      !CommandLine.arguments.contains("--probe") else { return }
                if Task.isCancelled { return }
                if enabled, let provider {
                    await session.start(provider, interval: .seconds(60))
                } else {
                    session.stop()
                }
            }
            .onChange(of: provider?.id) { previous, current in
                if previous != nil && previous != current {
                    session.stop()
                    enabled = false
                }
            }
            .onDisappear { session.stop() }
        }
    }

    @MainActor private func checkRemoval() async {
        guard let original = provider, !enabled else {
            print("Enable only the system switch and leave Show clock off")
            exit(1)
        }
        await session.start(original, interval: .seconds(60))
        await expect { session.replies == 1 }
        session.request(3)
        FileHandle.standardOutput.write(Data("REFRESH_PENDING\n".utf8))
        try? await Task.sleep(for: .seconds(10))
        print("Cached identities: \(clocks.count), accepted replies: \(session.replies)")
        guard session.replies == 1, !session.connected, session.status != "Connecting…" else {
            print("FAIL: late reply or retained connection")
            exit(1)
        }
        print("PASS: transport released before delayed reply")
        FileHandle.standardOutput.write(Data("REINSTALL_READY\n".utf8))
        session.stop()
        NSApp.terminate(nil)
    }

    @MainActor private func checkReinstall() async {
        guard let replacement = provider, !enabled else {
            print("Expected one enabled identity and Show clock off. Found \(clocks.count) identities")
            exit(1)
        }
        await session.start(replacement, interval: .seconds(60))
        await expect { session.replies == 1 && session.visible && session.connected && clocks.count == 1 }
        print("PASS: one usable clock in fresh host")
        session.stop()
        NSApp.terminate(nil)
    }

    @MainActor private func exercise(restart: Bool) async {
        guard let provider else { print("Enable the clock in the system browser first"); exit(1) }
        if restart {
            try? await Task.sleep(for: .seconds(5))
            print("restart enabled=\(enabled) launches=\(session.launches)")
            exit(!enabled && session.launches == 0 ? 0 : 1)
        }
        enabled = true
        await session.start(provider, interval: .seconds(2))
        await expect { session.replies == 1 && session.visible }
        session.request(1)
        await expect { session.replies == 2 }
        session.request(2)
        await expect { session.rejected == 1 }
        print("Rejected malformed timestamp")
        session.interrupt()
        await expect { session.status == "Unavailable" && session.visible }
        print("Unavailable after interruption")
        await session.start(provider, interval: .seconds(2))
        await expect { session.replies >= 4 }
        enabled = false
        session.stop()
        let before = [session.launches, session.requests, session.callbacks]
        print("Disabled: \(before)")
        try? await Task.sleep(for: .seconds(5))
        let after = [session.launches, session.requests, session.callbacks]
        print("After five seconds: \(after)")
        guard before == after, !session.connected, !session.visible else { exit(1) }
        NSApp.terminate(nil)
    }

    @MainActor private func expect(_ check: () -> Bool) async {
        for _ in 0..<100 {
            if check() { return }
            try? await Task.sleep(for: .milliseconds(50))
        }
        print("Timed out: \(session.status)")
        session.stop()
        exit(1)
    }
}
