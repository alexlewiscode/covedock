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
