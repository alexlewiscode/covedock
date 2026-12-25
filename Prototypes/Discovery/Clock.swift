import ExtensionFoundation
import Foundation

private final class ClockService: NSObject, ClockWire {
    func snapshot(_ sample: Int32, reply: @escaping @Sendable (Double, Int32) -> Void) {
        let now = Date().timeIntervalSince1970
        let stamp = sample == 1 ? now + 3600 : sample == 2 ? -1 : now
        let pid = ProcessInfo.processInfo.processIdentifier
        if sample == 3 {
            // Keep a diagnostic refresh in flight without blocking the XPC queue.
            DispatchQueue.global().asyncAfter(deadline: .now() + 8) { reply(stamp, pid) }
        } else {
            reply(stamp, pid)
        }
    }
}

@main
struct Clock: AppExtension {
    @AppExtensionPoint.Bind
    var extensionPoint: AppExtensionPoint {
        AppExtensionPoint.Identifier(host: "dev.covedock.prototype.host", name: "widget")
    }

    var configuration: some AppExtensionConfiguration {
        ConnectionHandler(onConnection: { connection in
            connection.exportedInterface = NSXPCInterface(with: ClockWire.self)
            connection.exportedObject = ClockService()
            connection.resume()
            return true
        })
    }
}
