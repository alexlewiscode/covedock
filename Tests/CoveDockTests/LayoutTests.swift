import CoveCore
import Foundation
import Testing

@Test func savedLayoutRoundTripAndRecovery() throws {
    let name = "CoveDockTests." + UUID().uuidString
    let store = try #require(UserDefaults(suiteName: name))
    defer { store.removePersistentDomain(forName: name) }
    let layout = Layout(edge: .right, autoHide: true, widgetIDs: ["dev.clock", "dev.battery"])
    layout.save(to: store)
    #expect(Layout.load(from: store) == layout)
    for fixture in ["broken", #"{"version":2,"edge":"right","autoHide":true,"widgetIDs":[]}"#,
                    #"{"version":1,"edge":"top","autoHide":true,"widgetIDs":["a","a"]}"#] {
        store.set(Data(fixture.utf8), forKey: "dock.layout")
        #expect(Layout.load(from: store) == Layout())
    }
}

@Test func groupingPreservesExistingLayouts() throws {
    let name = "CoveDockTests." + UUID().uuidString
    let store = try #require(UserDefaults(suiteName: name))
    defer { store.removePersistentDomain(forName: name) }
    let old = #"{"version":1,"edge":"right","autoHide":true,"widgetIDs":["z","a"]}"#
    store.set(Data(old.utf8), forKey: "dock.layout")
    var layout = Layout.load(from: store)
    #expect(layout.mode == .unified)
    #expect(layout.edge == .right && layout.autoHide)
    for mode in [SurfaceMode.islands, .unified] {
        for edge in DockEdge.allCases {
            layout.mode = mode
            layout.edge = edge
            layout.save(to: store)
            let restored = Layout.load(from: store)
            #expect(restored.mode == mode && restored.edge == edge)
            #expect(restored.widgetIDs == ["z", "a"])
        }
    }
}

@Test func moveAcrossIslandsAndReload() throws {
    let name = "CoveDockTests." + UUID().uuidString
    let store = try #require(UserDefaults(suiteName: name))
    defer { store.removePersistentDomain(forName: name) }
    var layout = Layout(widgetIDs: ["A", "offline", "B", "C"])
    layout.mode = .islands
    let visible = ["A", "B", "C"]
    let moved = layout.move("A", to: "C", visible: visible)
    #expect(moved)
    let stale = layout.move("A", to: "B", visible: visible)
    #expect(!stale)
    layout.save(to: store)
    var restored = Layout.load(from: store)
    #expect(restored.widgetIDs == ["B", "offline", "C", "A"])
    let reversedMove = restored.move("A", to: "B", visible: ["B", "C", "A"])
    #expect(reversedMove)
    #expect(restored.widgetIDs == ["A", "offline", "B", "C"])
}

@Test func appearanceResetPreservesLayout() throws {
    let name = "CoveDockTests." + UUID().uuidString
    let store = try #require(UserDefaults(suiteName: name))
    defer { store.removePersistentDomain(forName: name) }
    var original = Layout(edge: .right, autoHide: true, widgetIDs: ["Battery", "Clock"])
    original.mode = .islands
    var edited = original
    edited.appearance.size = .extraLarge
    edited.appearance.spacing = .roomy
    edited.save(to: store)
    var restored = Layout.load(from: store)
    #expect(restored == edited)
    restored.appearance = Appearance()
    restored.save(to: store)
    #expect(Layout.load(from: store) == original)
}

@Test func disablingKeepsPlacementAndSurvivesRestart() throws {
    let name = "CoveDockTests." + UUID().uuidString
    let store = try #require(UserDefaults(suiteName: name))
    defer { store.removePersistentDomain(forName: name) }
    var layout = Layout()
    for id in ["Clock", "Battery"] { layout.setVisibility(.visible, for: id) }
    layout.setVisibility(.disabled, for: "Clock")
    layout.save(to: store)
    var restored = Layout.load(from: store)
    #expect(restored.visibility(of: "Clock") == .disabled)
    #expect(restored.widgetIDs == ["Clock", "Battery"])
    #expect(restored.visibility(of: "Battery") == .visible)
    restored.setVisibility(.visible, for: "Clock")
    #expect(restored.widgetIDs.first == "Clock")
    restored.setVisibility(.hidden, for: "Clock")
    #expect(restored.visibility(of: "Clock") == .hidden)
    #expect(restored.widgetIDs == ["Battery"])
}

@Test func pinsKeepOrderWithoutDuplicates() throws {
    var layout = Layout()
    layout.pin("example.first")
    layout.pin("example.second")
    layout.pin("example.first")
    #expect(layout.widgetIDs == ["app:example.first", "app:example.second"])
    let data = try JSONEncoder().encode(layout)
    var restored = try JSONDecoder().decode(Layout.self, from: data)
    restored.unpin("example.first")
    #expect(restored.pinnedApps == ["example.second"])
    #expect(restored.widgetIDs == ["app:example.second"])
    #expect(restored.enabledProviders == ["app:example.second"])
}

@Test func shortcutGroupsKeepSavedOrderAndDecorationBoundaries() throws {
    let ids = (1...6).map { "app:\($0)" }
    let slots = ids + ["Battery", "app:7"]
    #expect(Layout.tileGroups(slots, grouped: false, decorations: [:]) == slots.map { [$0] })
    #expect(Layout.tileGroups(slots, grouped: true, decorations: [:]) ==
        [Array(ids.prefix(4)), Array(ids.suffix(2)), ["Battery"], ["app:7"]])
    #expect(Layout.tileGroups(ids, grouped: true, decorations: [ids[2]: .separator]) ==
        [Array(ids.prefix(2)), Array(ids.suffix(4))])
    var layout = Layout(widgetIDs: slots)
    layout.groupShortcuts = true
    let restored = try JSONDecoder().decode(Layout.self, from: JSONEncoder().encode(layout))
    #expect(restored == layout)
}

@Test func pickerFitsBesideDock() {
    for edge in DockEdge.allCases {
        let visible = CGRect(x: -520, y: 30, width: 520, height: 420)
        let dock = edge.frame(in: visible, size: CGSize(width: 120, height: 80))
        let picker = edge.pickerFrame(in: visible, dock: dock)
        #expect(visible.contains(picker))
        #expect(!picker.intersects(dock))
        #expect(!picker.isEmpty)
    }
}
