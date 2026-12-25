import CoveDockKit
import CoveRuntime
import Testing

private let clock = ProviderID("example.clock")

@Test func emptyInstallation() {
    let catalog = ProviderCatalog(installed: [])
    #expect(catalog.state(enabled: [clock]).enabledIDs.isEmpty)
}

@Test func disabledAndAmbiguousProvidersStayHidden() {
    let other = ProviderID("example.other")
    let catalog = ProviderCatalog(installed: [clock, other, clock])
    #expect(catalog.state(enabled: [clock]).enabledIDs.isEmpty)
    #expect(catalog.state(enabled: [clock, other]).enabledIDs == ["example.other"])
}

@Test func restoredOrderWinsOverDiscoveryOrder() {
    let second = ProviderID("example.second")
    let catalog = ProviderCatalog(installed: [second, clock])
    #expect(catalog.state(enabled: [clock, second]).enabledIDs == ["example.clock", "example.second"])
}
