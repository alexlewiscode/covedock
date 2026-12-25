import Foundation

// Fixed-width IPC only. A nonzero sample selects a diagnostic fixture.
@objc(PrototypeClockWire)
protocol ClockWire {
    func snapshot(_ sample: Int32, reply: @escaping @Sendable (Double, Int32) -> Void)
}

enum ClockStamp {
    static func decode(_ seconds: Double) -> Date? {
        guard seconds.isFinite, (0..<4_102_444_800).contains(seconds) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }
}
