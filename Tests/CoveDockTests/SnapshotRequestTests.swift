import CoveCore
import CoveDockKit
import CoveRuntime
import Foundation
import Testing

private final class FixtureService: NSObject, NSXPCListenerDelegate, SnapshotWire {
    let payload: Data
    let delay: Duration

    init(_ payload: Data, delay: Duration) {
        self.payload = payload
        self.delay = delay
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: SnapshotWire.self)
        connection.exportedObject = self
        connection.resume()
        return true
    }

    func perform(_ action: String, reply: @escaping @Sendable (Bool) -> Void) {
        reply(action == "open")
    }

    func snapshot(reply: @escaping @Sendable (Data) -> Void) {
        Task { [delay, payload] in
            try await Task.sleep(for: delay)
            reply(payload)
        }
    }
}

@MainActor private func request(_ data: Data, delay: Duration = .zero,
                     timeout: Duration = .seconds(2)) async throws -> Snapshot {
    let listener = NSXPCListener.anonymous()
    let service = FixtureService(data, delay: delay)
    listener.delegate = service
    listener.resume()
    defer {
        listener.invalidate()
        withExtendedLifetime(service) {}
    }
    let id = ProviderID("example.clock")
    var layout = Layout(widgetIDs: [id.bundleIdentifier])
    layout.enabledProviders = [id.bundleIdentifier]
    return try await ProviderCatalog(installed: [id]).snapshot(for: id, layout: layout,
        allowedActions: ["open"], timeout: timeout) {
        NSXPCConnection(listenerEndpoint: listener.endpoint)
    }
}

private func message(id: String = "example.clock", action: String = "open", expiry: Int64 = 4102444800) -> Data {
    Data("""
    {"version":{"major":1,"minor":1},"providerID":"\(id)","title":"Clock","value":"12:30",
     "generatedAt":1,"expiresAt":\(expiry),"actionIDs":["\(action)"]}
    """.utf8)
}

@Test func xpcRejectsInvalidReplies() async throws {
    typealias Failure = SnapshotRequest.Failure
    let cases: [(Data, Failure)] = [
        (Data(repeating: 0, count: SnapshotRequest.byteLimit + 1), .oversized),
        (Data("not JSON".utf8), .invalid),
        (message(id: "other"), .identity),
        (message(action: "remove"), .action),
        (message(expiry: 2), .stale)
    ]
    for (bytes, error) in cases {
        await #expect(throws: error) { try await request(bytes) }
    }
    let snapshot = try await request(message())
    #expect(snapshot.value == "12:30")
}

@MainActor
@Test func lateReplyDoesNotBlockMainActor() async throws {
    let start = ContinuousClock.now
    async let slow = request(message(), delay: .milliseconds(500), timeout: .milliseconds(200))
    try await Task.sleep(for: .milliseconds(30))
    #expect(start.duration(to: .now) < .milliseconds(200))
    do {
        _ = try await slow
        Issue.record("Late reply accepted")
    } catch {
        #expect(error as? SnapshotRequest.Failure == .timeout)
    }
    try await Task.sleep(for: .milliseconds(400))
    let next = try await request(message())
    #expect(next.providerID == "example.clock")
}

@Test func ineligibleProvidersNeverConnect() async {
    let id = ProviderID("example.clock")
    var layout = Layout(widgetIDs: [id.bundleIdentifier])
    for catalog in [ProviderCatalog(installed: [id]), ProviderCatalog(installed: []),
                    ProviderCatalog(installed: [id, id]), ProviderCatalog(installed: [id], revoked: [id])] {
        do {
            _ = try await catalog.snapshot(for: id, layout: layout, allowedActions: []) {
                Issue.record("Unexpected connection attempt")
                throw SnapshotRequest.Failure.transport
            }
            Issue.record("Ineligible request succeeded")
        } catch {
            #expect(error as? SnapshotRequest.Failure == .disabled)
        }
        layout.enabledProviders = [id.bundleIdentifier]
    }
}

@MainActor
@Test func sessionRoutesOnlyCurrentActions() async throws {
    let listener = NSXPCListener.anonymous()
    let service = FixtureService(message(), delay: .zero)
    listener.delegate = service
    listener.resume()
    defer { listener.invalidate(); withExtendedLifetime(service) {} }
    var replies: [Bool] = []
    let channel = ActionChannel(connect: { NSXPCConnection(listenerEndpoint: listener.endpoint) },
                                completion: { replies.append($0) })
    let session = ProviderSession(refresh: { try await request(message()) },
                                  publish: { _ in }, channel: channel, disconnect: {})
    let id = ProviderID("example.clock")
    session.update(UUID(), visible: true)
    let end = ContinuousClock.now + .seconds(4)
    while session.lastSnapshot == nil && ContinuousClock.now < end { await Task.yield() }
    let widget = session.content(for: id)
    #expect(!widget.perform("unknown"))
    #expect(widget.perform("open"))
    #expect(!widget.perform("open"))
    while replies.isEmpty && ContinuousClock.now < end { await Task.yield() }
    #expect(replies == [true])
    session.disable()
    #expect(!widget.perform("open"))
}
