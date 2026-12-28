import Foundation

package enum MinuteClock {
    package static func next(after date: Date) -> Date {
        Date(timeIntervalSince1970: (floor(date.timeIntervalSince1970 / 60) + 1) * 60)
    }

    package static func text(at date: Date, zone: TimeZone = .autoupdatingCurrent) -> String {
        var format = Date.FormatStyle(date: .omitted, time: .shortened)
        format.timeZone = zone
        return date.formatted(format)
    }
}

extension MinuteClock {
    package static func day(at date: Date, zone: TimeZone = .autoupdatingCurrent) -> String {
        var format = Date.FormatStyle().weekday(.abbreviated).month(.abbreviated).day()
        format.timeZone = zone
        return date.formatted(format)
    }
}
