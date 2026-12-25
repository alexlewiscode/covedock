import CoveCore
import CoveDockKit

// Pure projection of discovery and preferences. No provider launches.
package struct ProviderCatalog {
    private let installed: [ProviderID]

    package init(installed: [ProviderID]) {
        self.installed = installed
    }

    package func state(enabled: [ProviderID]) -> DockState {
        let counts = Dictionary(grouping: installed, by: { $0 })
        var seen = Set<ProviderID>()
        let ids = enabled.filter { counts[$0]?.count == 1 && seen.insert($0).inserted }
        return DockState(enabledIDs: ids.map(\.bundleIdentifier))
    }
}
