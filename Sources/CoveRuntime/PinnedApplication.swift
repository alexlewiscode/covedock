import AppKit

@MainActor
package enum PinnedApplication {
    package static func resolve(_ identifier: String) -> URL? {
        // Launch Services can open apps whose bundle contents the sandbox cannot read.
        // Re-query on every attempt so a moved or restored pin can recover.
        let workspace = NSWorkspace.shared
        return available(preferred: workspace.urlForApplication(withBundleIdentifier: identifier),
                         alternatives: workspace.urlsForApplications(withBundleIdentifier: identifier))
    }

    package static func available(preferred: URL?, alternatives: @autoclosure () -> [URL]) -> URL? {
        func exists(_ url: URL) -> Bool {
            var directory: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &directory) && directory.boolValue
        }
        if let preferred, exists(preferred) { return preferred }
        return alternatives().first { exists($0) }
    }

    package static func launch(_ identifier: String) async throws {
        guard let url = resolve(identifier) else { throw CocoaError(.fileNoSuchFile) }
        _ = try await NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }
}
