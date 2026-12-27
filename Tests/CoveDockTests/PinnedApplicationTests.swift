import CoveRuntime
import Foundation
import Testing

@MainActor @Test func registeredPinRecoversWithoutBundleReadAccess() throws {
    let files = FileManager.default
    let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let original = root.appendingPathComponent("Original.app")
    let moved = root.appendingPathComponent("Moved.app")
    try files.createDirectory(at: original, withIntermediateDirectories: true)
    defer { try? files.removeItem(at: root) }
    // Simulate Launch Services returning a directory without readable Info.plist metadata.
    #expect(PinnedApplication.available(preferred: original, alternatives: []) == original)
    try files.moveItem(at: original, to: moved)
    #expect(PinnedApplication.available(preferred: original, alternatives: [moved]) == moved)
    try files.removeItem(at: moved)
    #expect(PinnedApplication.available(preferred: original, alternatives: [moved]) == nil)
    try files.createDirectory(at: original, withIntermediateDirectories: false)
    #expect(PinnedApplication.available(preferred: nil, alternatives: [original]) == original)
}
