import CoveCore
import Foundation
import CoveDockKit
import CoveRuntime
import Testing

private let clock = ProviderID("example.clock")

@Test func emptyInstallation() {
    let catalog = ProviderCatalog(installed: [])
    #expect(catalog.state(placement: [clock.bundleIdentifier], enabled: [clock.bundleIdentifier]).enabledIDs.isEmpty)
}

@Test func disabledAndAmbiguousProvidersStayHidden() {
    let other = ProviderID("example.other")
    let catalog = ProviderCatalog(installed: [clock, other, clock])
    #expect(catalog.state(placement: [clock.bundleIdentifier], enabled: [clock.bundleIdentifier]).enabledIDs.isEmpty)
    #expect(catalog.state(placement: [clock.bundleIdentifier, other.bundleIdentifier], enabled: [clock.bundleIdentifier, other.bundleIdentifier]).enabledIDs == ["example.other"])
}

@Test func restoredOrderWinsOverDiscoveryOrder() {
    let second = ProviderID("example.second")
    let catalog = ProviderCatalog(installed: [second, clock])
    #expect(catalog.state(placement: [clock.bundleIdentifier, second.bundleIdentifier], enabled: [clock.bundleIdentifier, second.bundleIdentifier]).enabledIDs == ["example.clock", "example.second"])
}

@Test func restartRequiresFreshDiscoveryAndExplicitConsent() throws {
    let name = "Registry." + UUID().uuidString
    let store = try #require(UserDefaults(suiteName: name))
    defer { store.removePersistentDomain(forName: name) }
    let off = ProviderID("example.off")
    var layout = Layout(widgetIDs: [off.bundleIdentifier, clock.bundleIdentifier])
    func visible(_ installed: [ProviderID], revoked: Set<ProviderID> = []) -> [String] {
        ProviderCatalog(installed: installed, revoked: revoked)
            .state(placement: layout.widgetIDs, enabled: layout.enabledProviders ?? []).enabledIDs
    }
    #expect(visible([clock, off]).isEmpty)
    layout.enabledProviders = [clock.bundleIdentifier]
    layout.save(to: store)
    layout = Layout.load(from: store)
    #expect(visible([]).isEmpty)
    #expect(visible([clock, off], revoked: [clock]).isEmpty)
    #expect(visible([clock, clock, off]).isEmpty)
    #expect(visible([clock, off]) == [clock.bundleIdentifier])
    #expect(layout.widgetIDs.first == off.bundleIdentifier)
}
