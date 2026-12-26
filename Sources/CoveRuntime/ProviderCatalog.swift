import CoveCore
import CoveDockKit

// Discovery is a complete system snapshot. Only preferences and slots survive restart.
package struct ProviderCatalog {
    private let counts: [ProviderID: Int]
    private let revoked: Set<ProviderID>

    package init(installed: [ProviderID], revoked: Set<ProviderID> = []) {
        counts = installed.reduce(into: [:]) { $0[$1, default: 0] += 1 }
        self.revoked = revoked
    }

    package func state(placement: [String], enabled: Set<String>) -> DockState {
        var seen = Set<String>()
        return DockState(enabledIDs: placement.filter { name in
            let id = ProviderID(name)
            return enabled.contains(name) && counts[id] == 1 && !revoked.contains(id)
                && seen.insert(name).inserted
        })
    }
}
