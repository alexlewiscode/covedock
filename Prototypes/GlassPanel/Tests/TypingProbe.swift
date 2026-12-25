// Run from the package root after swift build. Only sends events inside this test app.
import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let window = NSWindow(contentRect: NSRect(x: 160, y: 180, width: 340, height: 80),
                      styleMask: [.titled], backing: .buffered, defer: false)
window.title = "CoveDock typing check"
let field = NSTextField(frame: NSRect(x: 20, y: 24, width: 300, height: 30))
window.contentView?.addSubview(field)
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(field)
app.activate(ignoringOtherApps: true)

@MainActor
func typeLetter(_ letter: String, key: UInt16) {
    guard app.isActive, window.isKeyWindow, let editor = field.currentEditor(),
          window.firstResponder === editor else {
        print("Input focus unavailable")
        exit(1)
    }
    let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                                timestamp: ProcessInfo.processInfo.systemUptime,
                                windowNumber: window.windowNumber, context: nil,
                                characters: letter, charactersIgnoringModifiers: letter,
                                isARepeat: false, keyCode: key)!
    app.sendEvent(event)
}

DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
    typeLetter("a", key: 0)
    let panel = Process()
    panel.executableURL = URL(fileURLWithPath: ".build/debug/GlassPanel")
    panel.arguments = ["--smoke-test-seconds", "4"]
    do { try panel.run() } catch { print(error); exit(1) }
    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
        typeLetter("b", key: 11)
        let result = field.currentEditor()?.string == "ab" && panel.isRunning
        print("Typing preserved: \(result)")
        panel.waitUntilExit()
        exit(result && panel.terminationStatus == 0 ? 0 : 1)
    }
}
app.run()
