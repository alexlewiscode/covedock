import CoveCore
import Foundation
import Testing

@Test func midnightAndZoneChange() throws {
    let midnight = Date(timeIntervalSince1970: 86400)
    #expect(MinuteClock.next(after: midnight.addingTimeInterval(-0.25)) == midnight)
    #expect(MinuteClock.next(after: midnight) == midnight.addingTimeInterval(60))
    let utc = try #require(TimeZone(secondsFromGMT: 0))
    let east = try #require(TimeZone(secondsFromGMT: 19800))
    #expect(MinuteClock.text(at: midnight, zone: east) ==
            MinuteClock.text(at: midnight.addingTimeInterval(19800), zone: utc))
    #expect(MinuteClock.text(at: midnight, zone: east) != MinuteClock.text(at: midnight, zone: utc))
}
