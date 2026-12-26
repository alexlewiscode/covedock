import Foundation
import Synchronization
import Testing
@testable import CoveDownloads
@testable import CoveMetrics

@Test func ratesDiscardDiscontinuities() {
    var meter = Throughput()
    let start = ContinuousClock.now
    func sample(_ second: Int, _ bytes: UInt64, _ name: String = "en0") -> Throughput.Rate? {
        meter.sample(interface: name, read: { _ in Traffic(received: bytes, sent: bytes / 2) },
                     now: start + .seconds(second))
    }
    #expect(sample(0, 100) == nil)
    #expect(sample(2, 300) == .init(down: 100, up: 50))
    #expect(sample(4, 10) == nil)
    #expect(sample(6, 100000, "en1") == nil)
    #expect(sample(60, 200000, "en1") == nil)
    meter.reset()
    #expect(sample(62, 200002, "en1") == nil)
    #expect(sample(64, 200006, "en1") == .init(down: 2, up: 1))
}

@Test @MainActor func directoryEventsAndRevocation() async throws {
    let fm = FileManager.default
    let folder = fm.temporaryDirectory.appending(path: UUID().uuidString)
    try fm.createDirectory(at: folder, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: folder) }
    let released = Mutex(false)
    let observer = RecentDownloads()
    try observer.watch(folder) { released.withLock { $0 = true } }
    func expectNames(_ names: [String]) async throws {
        for _ in 0..<100 where observer.names != names {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(observer.names == names)
    }
    let a = folder.appending(path: "a")
    let b = folder.appending(path: "b")
    try fm.createSymbolicLink(at: folder.appending(path: "link"), withDestinationURL: a)
    try Data().write(to: a)
    try await expectNames(["a"])
    try fm.moveItem(at: a, to: b)
    try await expectNames(["b"])
    try fm.removeItem(at: b)
    try await expectNames([])
    observer.revoke()
    try Data().write(to: a)
    try await Task.sleep(for: .milliseconds(100))
    #expect(released.withLock { $0 })
    #expect(observer.names.isEmpty)
}
