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
    @State private var activeID: String?
    @State private var retry = 0
    @State private var refreshed: [AppExtensionIdentity]?
    @State private var browserRevision = 0
    @State private var managing = false
    @State private var failure: String?
    @AppStorage("showClock") private var enabled = false

    private var clocks: [AppExtensionIdentity] {
        if let refreshed { return refreshed }
        return monitor?.identities.filter { $0.bundleIdentifier == "dev.covedock.prototype.clock.extension" } ?? []
    }

    private var provider: AppExtensionIdentity? {
        let matches = clocks
        return matches.count == 1 ? matches.first : nil
    }

    // On macOS 26.5 even a new Monitor can retain an unregistered UUID.
    // Read one independent snapshot per activation. Never poll for replacements.
    @MainActor private func connectClock() async -> String? {
        do {
            let snapshots = try AppExtensionIdentity.matching(appExtensionPointIDs: AppExtensionPoint.widget.id)
            for await snapshot in snapshots {
                guard !Task.isCancelled else { return nil }
                let matches = snapshot.filter { $0.bundleIdentifier == "dev.covedock.prototype.clock.extension" }
                guard matches.count == 1, let clock = matches.first else {
                    failure = matches.isEmpty ? "No enabled providers" : "Duplicate clock registrations"
                    return nil
                }
                failure = nil
                activeID = clock.id
                await session.start(clock, interval: .seconds(60))
                return clock.id
            }
        } catch {
            if !Task.isCancelled { failure = "Discovery failed: \(error)" }
        }
        return nil
    }

    var body: some Scene {
        Window("CoveDock · Extension discovery", id: "discovery") {
            VStack(alignment: .leading, spacing: 16) {
                Text(AppExtensionPoint.widget.id).font(.headline)
                Text("macOS controls Clock access. Enable Clock to let this host request the time from the Provider extension. Show clock starts requests. Turning access off stops them.")
                    .font(.callout).frame(maxWidth: 430, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                Button("Manage extensions…") { managing = true }
                    .sheet(isPresented: $managing) {
                        VStack {
                            Browser().frame(minWidth: 480, minHeight: 240)
                            Button("Done") { managing = false }
                        }.padding()
                    }
                Text(failure ?? (clocks.count > 1 ? "Duplicate clock registrations" : provider?.bundleIdentifier ?? "No enabled providers"))
                Toggle("Show clock", isOn: $enabled).disabled(provider == nil && !enabled)
                if enabled && !session.connected && session.status != "Connecting…" {
                    Button("Reconnect clock") { retry += 1 }
                }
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
            .task(id: enabled && monitor != nil ? retry : nil) {
                guard !CommandLine.arguments.contains("--reinstall-check"),
                      !CommandLine.arguments.contains("--removal-check"),
                      !CommandLine.arguments.contains("--exercise"),
                      !CommandLine.arguments.contains("--probe") else { return }
                if Task.isCancelled { return }
                if enabled, monitor != nil {
                    if await connectClock() == nil && !Task.isCancelled {
                        enabled = false
                    }
                } else {
                    activeID = nil
                    session.stop()
                }
            }
            // A retained Monitor can still list a revoked identity after Done.
            .onChange(of: managing) { _, open in
                if !open { failure = nil; browserRevision += 1 }
            }
            .task(id: browserRevision) {
                guard browserRevision > 0 else { return }
                do {
                    let updates = try AppExtensionIdentity.matching(appExtensionPointIDs: AppExtensionPoint.widget.id)
                    for await identities in updates {
                        guard !Task.isCancelled else { return }
                        refreshed = identities.filter { $0.bundleIdentifier == "dev.covedock.prototype.clock.extension" }
                    }
                } catch {
                    guard !Task.isCancelled else { return }
                    refreshed = []
                    enabled = false
                    session.stop()
                    failure = "Discovery failed: \(error)"
                }
            }
            .onChange(of: provider?.id) { previous, current in
                if previous != nil && previous != current && (current == nil || current != activeID) {
                    activeID = nil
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
        guard await connectClock() == original.id else { exit(1) }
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
        try? await Task.sleep(for: .seconds(15))
        guard let replacement = await connectClock(), replacement != original.id else {
            print("Expected one new registration: \(failure ?? "unchanged identity")")
            exit(1)
        }
        await expect { session.replies == 2 && session.connected && session.visible }
        print("PASS: replacement replied in host \(getpid())")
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
