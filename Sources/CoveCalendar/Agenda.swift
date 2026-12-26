import Foundation

struct Appointment: Equatable {
    let title: String
    let start: Date
    let end: Date
    let allDay: Bool
}

struct Agenda: Equatable {
    let next: Appointment?
    let refresh: Date

    init(events: [Appointment], now: Date, calendar: Calendar) {
        let eligible = events.filter { $0.end > now && $0.start < $0.end }
        // Prefer a timed meeting to an all-day banner. Break simultaneous starts consistently.
        next = eligible.min {
            if $0.allDay != $1.allDay { return !$0.allDay }
            if $0.start != $1.start { return $0.start < $1.start }
            if $0.end != $1.end { return $0.end < $1.end }
            return $0.title < $1.title
        }
        let midnight = calendar.dateInterval(of: .day, for: now)!.end
        refresh = eligible.flatMap { [$0.start, $0.end] }.filter { $0 > now }.min()
            .map { min($0, midnight) } ?? midnight
    }
}
