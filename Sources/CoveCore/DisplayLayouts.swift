import Foundation
import CoreGraphics
import ColorSync

package struct DisplayLayouts: Codable {
    package var fallback: Layout
    package var assignments: [UUID: Layout] = [:]

    package init(fallback: Layout) { self.fallback = fallback }

    package static func identifier(for display: CGDirectDisplayID) -> UUID? {
        guard let value = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue() else { return nil }
        return UUID(uuidString: CFUUIDCreateString(nil, value) as String)
    }

    package static func load(from store: UserDefaults = .standard) -> Self {
        var result = Self(fallback: Layout.load(from: store))
        if let data = store.data(forKey: "dock.displays.v1"),
           let saved = try? JSONDecoder().decode([UUID: Layout].self, from: data) {
            result.assignments = saved.filter { $0.value.isValid }
        }
        return result
    }

    package func save(to store: UserDefaults = .standard) throws {
        let data = try JSONEncoder().encode(assignments)
        fallback.save(to: store)
        store.set(data, forKey: "dock.displays.v1")
    }

    package func connected(_ ids: Set<UUID>) -> [UUID: Layout] {
        Dictionary(uniqueKeysWithValues: ids.map { ($0, assignments[$0] ?? fallback) })
    }
}

package struct DisplaySessions {
    private var active: Set<String> = []
    package init() {}

    // Reconcile one complete topology snapshot before starting or stopping any provider.
    package mutating func update(_ layouts: [UUID: Layout]) -> (start: Set<String>, stop: Set<String>) {
        let desired = layouts.values.reduce(into: Set<String>()) { ids, layout in
            ids.formUnion(layout.enabledProviders ?? [])
        }
        defer { active = desired }
        return (desired.subtracting(active), active.subtracting(desired))
    }
}
