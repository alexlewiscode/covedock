import AppKit

@MainActor
package enum PinnedApplication {
    package static func resolve(_ identifier: String) -> URL? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier),
              let bundle = Bundle(url: url), bundle.bundleIdentifier == identifier,
              let executable = bundle.executableURL,
              FileManager.default.isExecutableFile(atPath: executable.path) else { return nil }
        return url
    }

    package static func launch(_ identifier: String) async throws {
        guard let url = resolve(identifier) else { throw CocoaError(.fileNoSuchFile) }
        _ = try await NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }
}
