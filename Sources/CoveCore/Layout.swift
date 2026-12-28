import Foundation

package enum SurfaceMode: String, Codable, CaseIterable, Sendable {
    case unified, islands
}

package enum WidgetSize: String, Codable, CaseIterable, Sendable {
    case standard, large, extraLarge
    package var height: Double {
        switch self {
        case .standard: 44
        case .large: 52
        case .extraLarge: 60
        }
    }
}

package enum WidgetSpacing: Int, Codable, CaseIterable, Sendable {
    case compact = 8, standard = 10, roomy = 16
}

package struct Appearance: Codable, Equatable, Sendable {
    package var size: WidgetSize = .standard
    package var spacing: WidgetSpacing = .standard
    package init() {}
}

package struct Layout: Codable, Equatable, Sendable {
    private var version = 1
    // A missing value preserves layouts saved before grouping was introduced.
    private var surfaceMode: SurfaceMode?
    package var mode: SurfaceMode {
        get { surfaceMode ?? .unified }
        set { surfaceMode = newValue }
    }
    private var visualSettings: Appearance?
    package var appearance: Appearance {
        get { visualSettings ?? Appearance() }
        set { visualSettings = newValue == Appearance() ? nil : newValue }
    }
    package var edge: DockEdge
    package var autoHide: Bool
    package var groupShortcuts: Bool?
    package var pinnedApps: [String]?
    package var folderBookmark: Data?
    package var decorations: [String: Decoration]?
    package var enabledProviders: Set<String>?
    package var widgetIDs: [String]

    package init(edge: DockEdge = .bottom, autoHide: Bool = false, widgetIDs: [String] = []) {
        self.edge = edge
        self.autoHide = autoHide
        self.widgetIDs = widgetIDs
    }

    var isValid: Bool {
        version == 1 &&
            widgetIDs.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) &&
            Set(widgetIDs).count == widgetIDs.count
    }

    package static func load(from store: UserDefaults = .standard) -> Layout {
        guard let data = store.data(forKey: "dock.layout"),
              let layout = try? JSONDecoder().decode(Layout.self, from: data),
              layout.isValid else { return Layout() }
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

extension Layout {
    package enum Visibility: String, CaseIterable {
        case visible = "Visible", hidden = "Hidden", disabled = "Disabled"
    }

    package func visibility(of id: String) -> Visibility {
        guard enabledProviders?.contains(id) == true else { return .disabled }
        return widgetIDs.contains(id) ? .visible : .hidden
    }

    package mutating func setVisibility(_ value: Visibility, for id: String) {
        if enabledProviders == nil { enabledProviders = [] }
        if value == .disabled {
            enabledProviders?.remove(id)
            return
        }
        enabledProviders?.insert(id)
        if value == .hidden { widgetIDs.removeAll { $0 == id } }
        else if !widgetIDs.contains(id) { widgetIDs.append(id) }
    }
}

extension Layout {
    package mutating func pin(_ identifier: String) {
        if pinnedApps == nil { pinnedApps = [] }
        if pinnedApps?.contains(identifier) == false { pinnedApps?.append(identifier) }
        setVisibility(.visible, for: "app:" + identifier)
    }

    package mutating func unpin(_ identifier: String) {
        pinnedApps?.removeAll { $0 == identifier }
        let key = "app:" + identifier
        decorations?[key] = nil
        enabledProviders?.remove(key)
        widgetIDs.removeAll { $0 == key }
    }
}

package enum Decoration: String, Codable, CaseIterable, Sendable {
    case separator, spacer
}

extension Layout {
    package static func needsWelcome(in store: UserDefaults) -> Bool {
        !store.bool(forKey: "welcome.completed") && store.data(forKey: "dock.layout") == nil
    }
}

extension Layout {
    /// Group adjacent pins only. A decoration always starts a new group.
    package static func tileGroups(_ ids: [String], grouped: Bool,
                                   decorations: [String: Decoration]) -> [[String]] {
        var result: [[String]] = []
        for id in ids {
            if grouped, id.hasPrefix("app:"), decorations[id] == nil,
               let last = result.last, last.first?.hasPrefix("app:") == true, last.count < 4 {
                result[result.count - 1].append(id)
            } else {
                result.append([id])
            }
        }
        return result
    }
}
