import Foundation

package enum SurfaceMode: String, Codable, CaseIterable, Sendable {
    case unified, islands
}

package struct Layout: Codable, Equatable, Sendable {
    private var version = 1
    // A missing value preserves layouts saved before grouping was introduced.
    private var surfaceMode: SurfaceMode?
    package var mode: SurfaceMode {
        get { surfaceMode ?? .unified }
        set { surfaceMode = newValue }
    }
    package var edge: DockEdge
    package var autoHide: Bool
    package var widgetIDs: [String]

    package init(edge: DockEdge = .bottom, autoHide: Bool = false, widgetIDs: [String] = []) {
        self.edge = edge
        self.autoHide = autoHide
        self.widgetIDs = widgetIDs
    }

    package static func load(from store: UserDefaults = .standard) -> Layout {
        guard let data = store.data(forKey: "dock.layout"),
              let layout = try? JSONDecoder().decode(Layout.self, from: data),
              layout.version == 1,
              layout.widgetIDs.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }),
              Set(layout.widgetIDs).count == layout.widgetIDs.count else { return Layout() }
        return layout
    }

    package func save(to store: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { store.set(data, forKey: "dock.layout") }
    }
}

extension Layout {
    // Reorder only displayed slots. Unavailable providers keep their saved positions.
    @discardableResult
    package mutating func move(_ source: String, to target: String, visible: [String]) -> Bool {
        let ids = Set(visible)
        let slots = widgetIDs.indices.filter { ids.contains(widgetIDs[$0]) }
        guard source != target, slots.map({ widgetIDs[$0] }) == visible,
              let from = visible.firstIndex(of: source), let to = visible.firstIndex(of: target)
        else { return false }
        var result = visible
        result.insert(result.remove(at: from), at: to)
        for (index, id) in zip(slots, result) { widgetIDs[index] = id }
        return true
    }
}
