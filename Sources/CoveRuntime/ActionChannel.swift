import CoveDockKit
import Foundation

/// One in-flight action per provider. Sending is asynchronous and never retried.
@MainActor
package final class ActionChannel {
    private let connect: () throws -> NSXPCConnection
    private let completion: (Bool) -> Void
    private var connection: NSXPCConnection?
    private var deadline: Task<Void, Never>?
    private var generation = 0

    package init(connect: @escaping () throws -> NSXPCConnection,
                 completion: @escaping (Bool) -> Void) {
        self.connect = connect
        self.completion = completion
    }

    func send(_ action: String) -> Bool {
        guard connection == nil, !action.isEmpty, action.utf8.count <= 256,
              let link = try? connect() else { return false }
        connection = link
        let token = generation
        link.remoteObjectInterface = NSXPCInterface(with: SnapshotWire.self)
        link.resume()
        let finish: @Sendable (Bool) -> Void = { [weak self] accepted in
            Task { @MainActor in
                guard let self, self.generation == token else { return }
                self.cancel()
                self.completion(accepted)
            }
        }
        guard let proxy = link.remoteObjectProxyWithErrorHandler({ _ in finish(false) }) as? SnapshotWire
        else { cancel(); return false }
        deadline = Task {
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            finish(false)
        }
        proxy.perform(action, reply: finish)
        return true
    }

    func cancel() {
        generation += 1
        deadline?.cancel()
        deadline = nil
        connection?.invalidate()
        connection = nil
    }

    isolated deinit { cancel() }
}
