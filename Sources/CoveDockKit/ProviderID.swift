// Package-only until the extension contract has been validated.
package struct ProviderID: Hashable, Sendable {
    package let bundleIdentifier: String

    package init(_ bundleIdentifier: String) {
        self.bundleIdentifier = bundleIdentifier
    }
}
