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
