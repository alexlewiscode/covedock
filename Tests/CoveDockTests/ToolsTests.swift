import CoveCore
import CoveRuntime
import Foundation
import Testing

@Test func batteryStates() {
    #expect(BatteryReading.label(.init(capacity: 3, maximum: 4, charging: true)) == "75% · Charging")
    #expect(BatteryReading.label(.init(capacity: 45, maximum: 100, charging: false)) == "45%")
    #expect(BatteryReading.label(nil) == "No battery")
    #expect(BatteryReading(capacity: 1, maximum: 0, charging: false) == nil)
}

@Test func invalidBookmarkCannotOpen() {
    var opened = false
    #expect(throws: (any Error).self) {
        try FolderBookmark.access(Data([0]), renew: { _ in Issue.record("Unexpected renewal") },
                                  open: { _ in opened = true; return true })
    }
    #expect(!opened)
}
