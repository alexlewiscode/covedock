import CoveDockKit
import Foundation
import Testing

private func fixture(_ major: Int, _ minor: Int, extra: String = "") throws -> Snapshot {
    let json = """
    {"version":{"major":\(major),"minor":\(minor)},"providerID":"dev.example.clock",
     "title":"Clock","value":"12:30","generatedAt":100,"expiresAt":160\(extra)}
    """
    return try JSONDecoder().decode(Snapshot.self, from: Data(json.utf8))
}

@Test func snapshotCompatibility() throws {
    let first = try fixture(1, 0)
    #expect(first.actionIDs.isEmpty)
    #expect(!first.isFresh(at: 99))
    #expect(first.isFresh(at: 100))
    #expect(!first.isFresh(at: 160))
    let next = try fixture(1, 1, extra: #","actionIDs":["open"],"unknown":true"#)
    #expect(next.actionIDs == ["open"])
    #expect(try JSONDecoder().decode(Snapshot.self, from: JSONEncoder().encode(next)) == next)
    #expect(throws: Snapshot.Failure.unsupportedVersion) { try fixture(2, 0) }
    #expect(throws: Snapshot.Failure.invalidPayload) {
        try fixture(1, 1, extra: #","actionIDs":["open","open"]"#)
    }
}
