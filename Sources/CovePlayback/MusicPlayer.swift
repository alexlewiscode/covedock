import AppKit

public enum PlaybackAction: Sendable { case play, pause }

public enum PlaybackState: Equatable, Sendable {
    case disconnected, denied, unavailable, stopped, paused, playing

    public var action: PlaybackAction? {
        switch self {
        case .playing: .pause
        case .paused, .stopped: .play
        default: nil
        }
    }
}

/// A bounded, versioned view of the current Music item. Artwork is omitted when it is too large.
public struct PlaybackSnapshot: Codable, Equatable, Sendable {
    public let version: Int
    public let track: String
    public let artist: String
    public let progress: Double?
    public let artwork: Data?

    public init?(track: String, artist: String, position: Double?, duration: Double?, artwork: Data?) {
        let safeTrack = String(track.prefix(160)).trimmingCharacters(in: .whitespacesAndNewlines)
        let safeArtist = String(artist.prefix(160)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !safeTrack.isEmpty, !safeArtist.isEmpty else { return nil }
        self.version = 1
        self.track = safeTrack
        self.artist = safeArtist
        if let position, let duration, position.isFinite, duration.isFinite, duration > 0 {
            let value = position / duration
            self.progress = value.isFinite ? min(1, max(0, value)) : nil
        } else { self.progress = nil }
        self.artwork = artwork.flatMap { $0.count <= 1_048_576 ? $0 : nil }
    }

    private enum CodingKeys: String, CodingKey { case version, track, artist, progress, artwork }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let version = try values.decode(Int.self, forKey: .version)
        let track = try values.decode(String.self, forKey: .track)
        let artist = try values.decode(String.self, forKey: .artist)
        let progress = try values.decodeIfPresent(Double.self, forKey: .progress)
        let artwork = try values.decodeIfPresent(Data.self, forKey: .artwork)
        guard version == 1, track.count <= 160, artist.count <= 160,
              !track.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !artist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              progress == nil || (progress!.isFinite && (0...1).contains(progress!)), artwork == nil || artwork!.count <= 1_048_576 else {
            throw DecodingError.dataCorruptedError(forKey: .version, in: values, debugDescription: "Invalid playback snapshot")
        }
        self.version = version; self.track = track; self.artist = artist; self.progress = progress; self.artwork = artwork
    }
}

public protocol MusicTransport: Sendable {
    func state() -> PlaybackState
    func send(_ action: PlaybackAction) -> PlaybackState
}

// Keep blocking Apple event replies off the panel's main actor.
public actor MusicPlayer {
    private let transport: any MusicTransport
    public init(transport: any MusicTransport = AppleMusic()) { self.transport = transport }

    public func inspect() -> PlaybackState { transport.state() }

    public func snapshot() -> PlaybackSnapshot? {
        guard let music = transport as? AppleMusic else { return nil }
        return music.snapshot()
    }

    private var pending = false

    public func perform(_ action: PlaybackAction) async -> PlaybackState {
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

public struct AppleMusic: MusicTransport {
    public init() {}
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

    public func state() -> PlaybackState { run(nil) }
    public func send(_ action: PlaybackAction) -> PlaybackState { run(action) }

    public func snapshot() -> PlaybackSnapshot? {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").first,
              !app.isTerminated else { return nil }
        // Target one running process. Resolving by application name could relaunch Music.
        func property(_ key: String, of container: NSAppleEventDescriptor = .null()) -> NSAppleEventDescriptor? {
            guard !Task.isCancelled else { return nil }
            let record = NSAppleEventDescriptor.record()
            record.setDescriptor(NSAppleEventDescriptor(typeCode: code("prop")), forKeyword: code("want"))
            record.setDescriptor(container, forKeyword: code("from"))
            record.setDescriptor(NSAppleEventDescriptor(enumCode: code("prop")), forKeyword: code("form"))
            record.setDescriptor(NSAppleEventDescriptor(typeCode: code(key)), forKeyword: code("seld"))
            guard let object = record.coerce(toDescriptorType: code("obj ")) else { return nil }
            let query = event("core", "getd", pid: app.processIdentifier)
            query.setParam(object, forKeyword: keyDirectObject)
            return try? reply(query).paramDescriptor(forKeyword: keyDirectObject)
        }
        guard let track = property("pTrk"), let name = property("pnam", of: track)?.stringValue else { return nil }
        let artist = property("pArt", of: track)?.stringValue ?? ""
        let artwork = NSAppleEventDescriptor.record()
        artwork.setDescriptor(NSAppleEventDescriptor(typeCode: code("cArt")), forKeyword: code("want"))
        artwork.setDescriptor(track, forKeyword: code("from"))
        artwork.setDescriptor(NSAppleEventDescriptor(enumCode: code("indx")), forKeyword: code("form"))
        artwork.setDescriptor(NSAppleEventDescriptor(int32: 1), forKeyword: code("seld"))
        let data = artwork.coerce(toDescriptorType: code("obj ")).flatMap { property("pRaw", of: $0)?.data }
        return PlaybackSnapshot(track: name, artist: artist.isEmpty ? "Unknown artist" : artist,
            position: property("pPos")?.doubleValue, duration: property("pDur", of: track)?.doubleValue,
            artwork: data)
    }
}
