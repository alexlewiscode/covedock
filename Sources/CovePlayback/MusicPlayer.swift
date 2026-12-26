import AppKit

enum PlaybackAction: Sendable { case play, pause }

enum PlaybackState: Equatable, Sendable {
    case disconnected, denied, unavailable, stopped, paused, playing

    var action: PlaybackAction? {
        switch self {
        case .playing: .pause
        case .paused, .stopped: .play
        default: nil
        }
    }
}

protocol MusicTransport: Sendable {
    func state() -> PlaybackState
    func send(_ action: PlaybackAction) -> PlaybackState
}

// Keep blocking Apple event replies off the panel's main actor.
actor MusicPlayer {
    private let transport: any MusicTransport
    init(transport: any MusicTransport = AppleMusic()) { self.transport = transport }

    func inspect() -> PlaybackState { transport.state() }

    private var pending = false

    func perform(_ action: PlaybackAction) async -> PlaybackState {
        guard !pending, !Task.isCancelled else { return .unavailable }
        let current = transport.state()
        guard current.action == action else { return current }
        pending = true
        defer { pending = false }
        var result = transport.send(action)
        // Music can acknowledge a command before its state changes.
        for delay in [100, 250, 650] {
            guard result.action == action else { return result }
            do { try await Task.sleep(for: .milliseconds(delay)) }
            catch { return .unavailable }
            result = transport.state()
        }
        return result
    }
}

struct AppleMusic: MusicTransport {
    private func code(_ string: String) -> UInt32 {
        string.utf8.reduce(0) { ($0 << 8) | UInt32($1) }
    }

    private func event(_ suite: String, _ command: String, pid: pid_t) -> NSAppleEventDescriptor {
        NSAppleEventDescriptor(eventClass: code(suite), eventID: code(command),
                               targetDescriptor: NSAppleEventDescriptor(processIdentifier: pid),
                               returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
    }

    private func reply(_ event: NSAppleEventDescriptor) throws -> NSAppleEventDescriptor {
        let response = try event.sendEvent(options: [.waitForReply, .neverInteract], timeout: 2)
        if let number = response.paramDescriptor(forKeyword: keyErrorNumber)?.int32Value, number != 0 {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(number))
        }
        return response
    }

    private func run(_ action: PlaybackAction?) -> PlaybackState {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").first,
              !app.isTerminated else { return .disconnected }
        let pid = app.processIdentifier
        do {
            if let action {
                _ = try reply(event("hook", action == .play ? "Play" : "Paus", pid: pid))
            }
            let query = event("core", "getd", pid: pid)
            let record = NSAppleEventDescriptor.record()
            record.setDescriptor(NSAppleEventDescriptor(typeCode: code("prop")), forKeyword: code("want"))
            record.setDescriptor(.null(), forKeyword: code("from"))
            record.setDescriptor(NSAppleEventDescriptor(enumCode: code("prop")), forKeyword: code("form"))
            record.setDescriptor(NSAppleEventDescriptor(typeCode: code("pPlS")), forKeyword: code("seld"))
            guard let property = record.coerce(toDescriptorType: code("obj ")) else { return .unavailable }
            query.setParam(property, forKeyword: keyDirectObject)
            let value = try reply(query).paramDescriptor(forKeyword: keyDirectObject)?.enumCodeValue
            switch value {
            case code("kPSP"): return .playing
            case code("kPSp"): return .paused
            case code("kPSS"): return .stopped
            default: return .unavailable
            }
        } catch {
            switch (error as NSError).code {
            case -1743: return .denied
            case -600, -609: return .disconnected
            default: return .unavailable
            }
        }
    }

    func state() -> PlaybackState { run(nil) }
    func send(_ action: PlaybackAction) -> PlaybackState { run(action) }
}
