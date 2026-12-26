import CoveCore
import CoveDockKit
import Foundation

extension ProviderCatalog {
    /// Only create the dedicated connection after resolving current eligibility.
    package func snapshot(for provider: ProviderID, layout: Layout, allowedActions: Set<String>,
                          timeout: Duration = .seconds(2),
                          isolation: isolated (any Actor)? = #isolation,
                          connect: () throws -> NSXPCConnection) async throws -> Snapshot {
        try Task.checkCancellation()
        let current = state(placement: layout.widgetIDs, enabled: layout.enabledProviders ?? [])
        guard current.enabledIDs.contains(provider.bundleIdentifier) else {
            throw SnapshotRequest.Failure.disabled
        }
        return try await SnapshotRequest.fetch(connection: connect(), provider: provider,
                                               allowedActions: allowedActions, timeout: timeout)
    }
}

package enum SnapshotRequest {
    package enum Failure: Error, Equatable {
        case disabled, transport, timeout, oversized, invalid, identity, stale, action
    }

    package static let byteLimit = 64 * 1024

    fileprivate static func fetch(connection: NSXPCConnection, provider: ProviderID,
                              allowedActions: Set<String>, timeout: Duration = .seconds(2)) async throws -> Snapshot {
        let deadline = ContinuousClock.now + timeout
        let (responses, sink) = AsyncStream<Result<Data, Failure>>.makeStream(bufferingPolicy: .bufferingOldest(1))
        let timer = Task {
            try await Task.sleep(until: deadline)
            sink.yield(.failure(.timeout))
        }
        defer {
            timer.cancel()
            sink.finish()
            connection.invalidate()
        }
        try Task.checkCancellation()
        connection.remoteObjectInterface = NSXPCInterface(with: SnapshotWire.self)
        connection.resume()
        guard let proxy = connection.remoteObjectProxyWithErrorHandler({ _ in
            sink.yield(.failure(.transport))
        }) as? SnapshotWire else { throw Failure.transport }
        proxy.snapshot { data in
            sink.yield(data.count > byteLimit ? .failure(.oversized) : .success(data))
        }
        for await response in responses {
            try Task.checkCancellation()
            guard ContinuousClock.now < deadline else { throw Failure.timeout }
            let bytes = try response.get()
            guard let snapshot = try? JSONDecoder().decode(Snapshot.self, from: bytes) else {
                throw Failure.invalid
            }
            guard snapshot.providerID == provider.bundleIdentifier else { throw Failure.identity }
            guard snapshot.isFresh(at: Int64(Date().timeIntervalSince1970)) else { throw Failure.stale }
            guard snapshot.actionIDs.count <= 16,
                  snapshot.actionIDs.allSatisfy(allowedActions.contains) else { throw Failure.action }
            guard ContinuousClock.now < deadline else { throw Failure.timeout }
            return snapshot
        }
        throw CancellationError()
    }
}
