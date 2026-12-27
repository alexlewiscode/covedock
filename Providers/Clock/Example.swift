import Foundation

enum Example {
    static func snapshot(id: String, now: Int64) async throws -> Data {
        let local = MinuteClock.text(at: Date(timeIntervalSince1970: Double(now)))
        return try Snapshot.encode(id: id, title: "Clock", value: local, now: now)
    }
}
