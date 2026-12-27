import Foundation

/// Internal wire format pending validation with independent providers.
package struct Snapshot: Codable, Equatable, Sendable {
    package struct Version: Codable, Equatable, Sendable {
        package let major: Int
        package let minor: Int
    }

    package enum Failure: Error, Equatable {
        case unsupportedVersion, invalidPayload
    }

    package let version: Version
    package let providerID: String
    package let title: String
    package let value: String
    package let generatedAt: Int64
    package let expiresAt: Int64
    package let actionIDs: [String]

    private enum CodingKeys: CodingKey {
        case version, providerID, title, value, generatedAt, expiresAt, actionIDs
    }

    package init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        version = try fields.decode(Version.self, forKey: .version)
        guard version.major == 1, version.minor >= 0 else { throw Failure.unsupportedVersion }
        providerID = try fields.decode(String.self, forKey: .providerID)
        title = try fields.decode(String.self, forKey: .title)
        value = try fields.decode(String.self, forKey: .value)
        generatedAt = try fields.decode(Int64.self, forKey: .generatedAt)
        expiresAt = try fields.decode(Int64.self, forKey: .expiresAt)
        actionIDs = try fields.decodeIfPresent([String].self, forKey: .actionIDs) ?? []
        guard generatedAt < expiresAt, Set(actionIDs).count == actionIDs.count,
              ([providerID, title, value] + actionIDs).allSatisfy({
                  !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              }) else { throw Failure.invalidPayload }
    }

    package func isFresh(at seconds: Int64) -> Bool {
        generatedAt <= seconds && seconds < expiresAt
    }
}

extension Snapshot {
    /// Encode a read-only 1.0 snapshot. Times are Unix seconds.
    package static func encode(id: String, title: String, value: String, now: Int64) throws -> Data {
        guard now <= Int64.max - 60 else { throw Failure.invalidPayload }
        let bytes = try JSONSerialization.data(withJSONObject: [
            "version": ["major": 1, "minor": 0], "providerID": id,
            "title": title, "value": value, "generatedAt": now, "expiresAt": now + 60
        ])
        guard bytes.count <= 65536 else { throw Failure.invalidPayload }
        _ = try JSONDecoder().decode(Self.self, from: bytes)
        return bytes
    }
}
