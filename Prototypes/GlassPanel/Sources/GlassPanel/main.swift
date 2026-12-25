import AppKit
import SwiftUI
import Darwin

@main
struct GlassPanelApp: App {
    @NSApplicationDelegateAdaptor(PanelAppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class PanelAppDelegate: NSObject, NSApplicationDelegate {
    private var panel: NSPanel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        if let duration = Self.smokeTestDuration {
            let frontmost = NSWorkspace.shared.frontmostApplication
            runSmokeTest(duration: duration, initialBundle: frontmost?.bundleIdentifier ?? "unknown", initialPID: frontmost?.processIdentifier ?? 0)
        } else {
            showPanel()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func showPanel() {
        let content = ClockView().frame(width: 248, height: 94).padding(12)
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 272, height: 118),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        panel.contentView = NSHostingView(rootView: content)
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hasShadow = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.center()
        panel.orderFrontRegardless()
        self.panel = panel
    }

    private func runSmokeTest(duration: TimeInterval, initialBundle: String, initialPID: pid_t) {
        let workspace = NSWorkspace.shared
        print("SMOKE initial_frontmost=\(initialBundle) pid=\(initialPID)")
        showPanel()
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            guard let self else { return }
            let frontmost = workspace.frontmostApplication
            let bundle = frontmost?.bundleIdentifier ?? "unknown"
            let pid = frontmost?.processIdentifier ?? 0
            let isKey = self.panel?.isKeyWindow ?? false
            let isVisible = self.panel?.isVisible ?? false
            let appActive = NSApp.isActive
            let passed = initialPID > 0 && bundle == initialBundle && pid == initialPID && isVisible && !isKey && !appActive
            print("SMOKE final_frontmost=\(bundle) pid=\(pid) panel_visible=\(isVisible) panel_is_key=\(isKey) app_active=\(appActive)")
            print("SMOKE focus_preserved=\(passed)")
            fflush(stdout)
            exit(passed ? EXIT_SUCCESS : EXIT_FAILURE)
        }
    }

    private static var smokeTestDuration: TimeInterval? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--smoke-test-seconds"),
              args.indices.contains(index + 1), let duration = TimeInterval(args[index + 1]), duration > 0 else { return nil }
        return duration
    }
}

private struct ClockView: View {
    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 5) {
                Text(context.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                Text(context.date.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 38, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 28))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Current time")
            .accessibilityValue(context.date.formatted(date: .complete, time: .shortened))
        }
    }
}
