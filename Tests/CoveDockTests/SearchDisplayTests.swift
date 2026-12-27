import Foundation
import Testing
import CoveCore
@testable import CoveSearch

@Test func reverseDisplayReconnect() throws {
    let a = UUID(), b = UUID()
    let suite = UUID().uuidString
    let store = try #require(UserDefaults(suiteName: suite))
    defer { store.removePersistentDomain(forName: suite) }
    var shared = Layout(edge: .bottom)
    shared.setVisibility(.visible, for: "clock")
    var other = shared
    other.edge = .left
    other.setVisibility(.visible, for: "weather")
    var saved = DisplayLayouts(fallback: shared)
    saved.assignments[b] = other
    try saved.save(to: store)
    let layouts = DisplayLayouts.load(from: store)
    var sessions = DisplaySessions()
    #expect(layouts.connected([a,b]) == [a: shared, b: other])
    #expect(sessions.update(layouts.connected([a])).start == ["clock"])
    #expect(sessions.update(layouts.connected([a,b])).start == ["weather"])
    #expect(sessions.update([:]).stop == ["clock","weather"])
    #expect(sessions.update(layouts.connected([b])).start == ["clock","weather"])
    #expect(sessions.update(layouts.connected([b,a])).start.isEmpty)
    #expect(sessions.update(layouts.connected([a])).stop == ["weather"])
}

@Test @MainActor func obsoleteSearchCannotPublish() async throws {
    let search = LocalSearch()
    let scope = URL(fileURLWithPath: "/System/Applications")
    search.search("Calculator", in: scope)
    try await Task.sleep(for: .milliseconds(175))
    search.search("Notes", in: scope)
    search.search("", in: scope)
    try await Task.sleep(for: .milliseconds(250))
    #expect(search.results.isEmpty)
}
