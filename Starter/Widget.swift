import ExtensionFoundation
import Foundation

private final class Service: NSObject, SnapshotWire {
    func perform(_ action: String, reply: @escaping @Sendable (Bool) -> Void) { reply(false) }

    func snapshot(reply: @escaping @Sendable (Data) -> Void) {
        guard let id = Bundle.main.bundleIdentifier else { reply(Data()); return }
        Task {
            let bytes = try? await Example.snapshot(id: id, now: Int64(Date().timeIntervalSince1970))
            reply(bytes ?? Data())
        }
    }
}

@main
struct Widget: AppExtension {
    @AppExtensionPoint.Bind
    var extensionPoint: AppExtensionPoint {
        AppExtensionPoint.Identifier(host: "dev.covedock.example.host", name: "widget")
    }

    var configuration: some AppExtensionConfiguration {
        ConnectionHandler(onConnection: { connection in
            connection.exportedInterface = NSXPCInterface(with: SnapshotWire.self)
            connection.exportedObject = Service()
            connection.resume()
            return true
        })
    }
}
