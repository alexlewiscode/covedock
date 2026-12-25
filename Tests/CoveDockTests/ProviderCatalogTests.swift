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

@Test func ciFailureProbe() { Issue.record("Intentional failure for #14") }
