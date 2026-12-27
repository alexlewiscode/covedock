import Foundation

private enum Problem: String, Error {
    case oversized, malformed, wrongIdentity, stale, unexpectedAction, ignoredCancellation
    case acceptedInvalid, unexpectedFailure
}

@main
struct Compatibility {
    private static let id = "dev.covedock.example.extension"
    private static let now: Int64 = 1_800_000_000

    private static func validate(_ data: Data) throws -> Snapshot {
        guard data.count <= 65536 else { throw Problem.oversized }
        guard let item = try? JSONDecoder().decode(Snapshot.self, from: data) else { throw Problem.malformed }
        guard item.providerID == id else { throw Problem.wrongIdentity }
        guard item.isFresh(at: now) else { throw Problem.stale }
        guard item.actionIDs.isEmpty else { throw Problem.unexpectedAction }
        return item
    }

    private static func reject(_ data: Data, as expected: Problem) throws {
        do { _ = try validate(data) }
        catch let reason as Problem {
            guard reason == expected else { throw Problem.unexpectedFailure }
            return
        }
        throw Problem.acceptedInvalid
    }

    private static func check() async throws {
        let data = try await Example.snapshot(id: id, now: now)
        let item = try validate(data)
        print("Snapshot", item.title, item.value)
        guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Problem.malformed
        }
        object["version"] = ["major": 1, "minor": 99]
        _ = try validate(JSONSerialization.data(withJSONObject: object))
        object["version"] = ["major": 2, "minor": 0]
        try reject(JSONSerialization.data(withJSONObject: object), as: .malformed)
        try reject(Data(), as: .malformed)
        try reject(Data(count: 65537), as: .oversized)
        try reject(Snapshot.encode(id: id, title: "Test", value: "Old", now: now - 60), as: .stale)
        try reject(Snapshot.encode(id: "other", title: "Test", value: "OK", now: now), as: .wrongIdentity)
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await Example.snapshot(id: id, now: now)
        }
        do {
            _ = try await cancelled.value
            throw Problem.ignoredCancellation
        } catch is CancellationError {}
    }

    static func main() async {
        do {
            try await check()
            print("PASS versioning, identity, freshness, size, malformed replies and cancellation")
        } catch {
            print("FAIL", error)
            exit(1)
        }
    }
}
