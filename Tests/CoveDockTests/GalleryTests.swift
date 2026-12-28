import CoveCore
import Foundation
import Testing

private func gallerySample() throws -> [String: Any] {
    #if SWIFT_PACKAGE
    let path = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "Gallery/sample.json")
    #else
    final class FixtureBundle {}
    let path = try #require(Bundle(for: FixtureBundle.self).url(forResource: "sample", withExtension: "json"))
    #endif
    return try #require(JSONSerialization.jsonObject(with: Data(contentsOf: path)) as? [String: Any])
}

@Test func offlineGalleryOnlyOffersCompatibleItems() throws {
    let row = try gallerySample()
    func decode(_ rows: [[String: Any]]) throws -> [GalleryItem] {
        try GalleryItem.compatible(in: JSONSerialization.data(withJSONObject: rows))
    }
    #expect(try decode([]).isEmpty)
    let item = try #require(decode([row]).first)
    #expect(item.name == "Focus example")
    #expect(item.installation.hasSuffix("/Starter/README.md"))
    #expect(throws: GalleryItem.Failure.self) { try decode([row, row]) }
    for key in ["sdkMajor", "minimumMacOS"] {
        var changed = row
        changed[key] = 99
        #expect(try decode([changed]).isEmpty)
    }
    for link in ["file:///tmp/x", "https://github.com.evil.invalid/org/app/blob/main/README.md",
                 item.source + "/blob/../README.md", item.source + "/releases/download/v1/App.dmg"] {
        var changed = row
        changed["installation"] = link
        #expect(throws: GalleryItem.Failure.self) { try decode([changed]) }
    }
}
