import Foundation

package struct GalleryItem: Decodable, Identifiable, Sendable {
    package let name, appID, extensionID, teamID, license, permissions, removal: String
    package let schemaVersion, sdkMajor, minimumMacOS: Int
    package let source, installation, support: String
    package var id: String { extensionID }

    package enum Failure: Error { case invalid }

    package static func compatible(in data: Data) throws -> [Self] {
        guard data.count <= 1_048_576 else { throw Failure.invalid }
        let items = try JSONDecoder().decode([Self].self, from: data)
        var identities = Set<String>()
        for item in items {
            guard item.schemaVersion == 1,
                  item.appID.wholeMatch(of: /[a-z][a-z0-9-]*(\.[a-z][a-z0-9-]*){2,}/) != nil,
                  item.extensionID.hasPrefix(item.appID + "."),
                  item.extensionID.wholeMatch(of: /[a-z][a-z0-9-]*(\.[a-z][a-z0-9-]*){3,}/) != nil,
                  item.teamID.wholeMatch(of: /[A-Z0-9]{10}/) != nil,
                  identities.insert(item.appID).inserted, identities.insert(item.id).inserted,
                  item.source.wholeMatch(of: /https:\/\/github\.com\/[A-Za-z0-9-]+\/[A-Za-z0-9_-][A-Za-z0-9_.-]*/) != nil,
                  !item.source.hasSuffix(".git"),
                  item.installation.hasPrefix(item.source + "/blob/"),
                  item.installation.dropFirst(item.source.count).wholeMatch(of: /\/blob(\/[A-Za-z0-9_-][A-Za-z0-9_.-]*)+\.md/) != nil,
                  [item.source + "/issues", item.source + "/discussions"].contains(item.support)
            else { throw Failure.invalid }
        }
        return items.filter { $0.sdkMajor == 1 && $0.minimumMacOS == 26 }
    }
}
