import CoveCore
import CoveDockKit

// Pure projection of discovery and preferences. No provider launches.
package struct ProviderCatalog {
    private let installed: [ProviderID]

    package init(installed: [ProviderID]) {
        self.installed = installed
    }

    package func state(enabled: Set<ProviderID>) -> DockState {
        let counts = Dictionary(grouping: installed, by: { $0 })
        let ids = installed.filter { enabled.contains($0) && counts[$0]?.count == 1 }
        return DockState(enabledIDs: ids.map(\.bundleIdentifier))
    }
}
