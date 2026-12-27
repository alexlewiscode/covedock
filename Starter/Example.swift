import Foundation

enum Example {
    static func snapshot(id: String, now: Int64) async throws -> Data {
        try Task.checkCancellation()
        let data = try Snapshot.encode(id: id, title: "Focus", value: "25 min", now: now)
        try Task.checkCancellation()
        return data
    }
}
