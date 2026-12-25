import ExtensionFoundation

@main
struct Clock: AppExtension {
    @AppExtensionPoint.Bind
    var extensionPoint: AppExtensionPoint {
        AppExtensionPoint.Identifier(host: "dev.covedock.prototype.host", name: "widget")
    }

    var configuration: some AppExtensionConfiguration {
        // Discovery only. Do not accept clients until the XPC experiment.
        ConnectionHandler(onConnection: { _ in false })
    }
}
