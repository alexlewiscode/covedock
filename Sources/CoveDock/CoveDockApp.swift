import AppKit
import CoveCore
import CoveDesign
import CoveRuntime
import SwiftUI

@main
struct CoveDockApp: App {
    @NSApplicationDelegateAdaptor(DockController.self) private var controller

    var body: some Scene {
        Settings { EmptyView() }
    }
}

private final class DockPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    var selectEdge: ((DockEdge) -> Void)?

    override func keyDown(with event: NSEvent) {
        switch event.specialKey {
        case .upArrow: selectEdge?(.top)
        case .downArrow: selectEdge?(.bottom)
        case .leftArrow: selectEdge?(.left)
        case .rightArrow: selectEdge?(.right)
        default: super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}

@MainActor
private final class DockController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let state = ProviderCatalog(installed: []).state(enabled: [])
    private let panel = DockPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                  backing: .buffered, defer: false)
    private var item: NSStatusItem?
    private var edge = DockEdge.bottom

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.title = "CoveDock"
        panel.selectEdge = { [weak self] in self?.place($0) }
        place(edge)
        if CommandLine.arguments.contains("--smoke-test") {
            smokeTest()
            return
        }
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName: "rectangle.bottomthird.inset.filled",
                                       accessibilityDescription: "CoveDock")
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        item = status
        show()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector) -> NSMenuItem {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            entry.target = self
            return entry
        }
        _ = add(panel.isVisible ? "Hide CoveDock" : "Show CoveDock", #selector(toggle))
        _ = add("Focus CoveDock (arrow keys)", #selector(focus))
        menu.addItem(.separator())
        for option in DockEdge.allCases {
            let entry = add(option.rawValue.capitalized, #selector(move(_:)))
            entry.representedObject = option.rawValue
            entry.state = option == edge ? .on : .off
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit CoveDock", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private func place(_ selection: DockEdge) {
        edge = selection
        let view = NSHostingView(rootView: DockSurface(state: state, vertical: edge.vertical))
        panel.contentView = view
        reposition()
    }

    private func reposition() {
        guard let screen = panel.screen ?? NSScreen.main, let view = panel.contentView else { return }
        panel.setFrame(edge.frame(in: screen.visibleFrame, size: view.fittingSize), display: true)
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { reposition() }

    private func show() {
        reposition()
        panel.orderFrontRegardless()
    }

    @objc private func toggle() {
        if panel.isVisible { panel.orderOut(nil) } else { show() }
    }

    @objc private func focus() {
        show()
        panel.makeKey()
    }

    @objc private func move(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let option = DockEdge(rawValue: raw) else { return }
        place(option)
        show()
    }

    private func smokeTest() {
        let workspace = NSWorkspace.shared
        let before = workspace.frontmostApplication?.processIdentifier
        precondition(before != nil && state.enabledIDs.isEmpty)
        for cycle in 0..<3 {
            for option in DockEdge.allCases {
                place(option)
                show()
                precondition(panel.isVisible && !panel.isKeyWindow)
                precondition(NSApp.windows.filter { $0 is DockPanel }.count == 1)
                precondition(panel.screen?.visibleFrame.contains(panel.frame) == true && !panel.frame.isEmpty)
                let visible = panel.screen!.visibleFrame
                let expected = option.frame(in: visible, size: panel.frame.size)
                if cycle == 0 { print(option.rawValue, panel.frame, visible) }
                precondition(abs(panel.frame.minX - expected.minX) <= 1 && abs(panel.frame.minY - expected.minY) <= 1)
                toggle()
                precondition(!panel.isVisible)
            }
        }
        focus()
        precondition(panel.isKeyWindow)
        func sendKey(_ key: UInt32, code: UInt16) {
            let characters = String(UnicodeScalar(key)!)
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                context: nil, characters: characters, charactersIgnoringModifiers: characters,
                isARepeat: false, keyCode: code)!
            panel.sendEvent(event)
        }
        sendKey(UInt32(NSEvent.SpecialKey.upArrow.rawValue), code: 126)
        precondition(edge == .top && panel.isKeyWindow)
        sendKey(27, code: 53)
        precondition(!panel.isVisible && !panel.isKeyWindow)
        precondition(before == workspace.frontmostApplication?.processIdentifier)
        print("PASS: empty host, 12 show/hide cycles, four edges, keyboard focus and dismissal")
        NSApp.terminate(nil)
    }
}
