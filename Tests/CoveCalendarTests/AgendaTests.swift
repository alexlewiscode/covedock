import Foundation
import Testing
@testable import CoveCalendar

@Test func emptyAndLocalMidnight() throws {
    let now = Date(timeIntervalSince1970: 0)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 19800))
    let result = Agenda(events: [], now: now, calendar: calendar)
    #expect(result.next == nil)
    #expect(result.refresh.timeIntervalSince(now) == 66600)
    calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 8)))
    #expect(Agenda(events: [], now: start, calendar: calendar).refresh.timeIntervalSince(start) == 23 * 3600)
}

@Test func overlapAndAllDay() {
    let now = Date(timeIntervalSince1970: 0)
    let day = Appointment(title: "Day", start: now, end: now + 86400, allDay: true)
    let first = Appointment(title: "First", start: now, end: now + 1800, allDay: false)
    let second = Appointment(title: "Next", start: now + 900, end: now + 2400, allDay: false)
    let events = [second, day, first]
    func at(_ seconds: Double) -> Agenda {
        Agenda(events: events, now: now + seconds, calendar: .current)
    }
    #expect(at(0).next == first)
    #expect(at(1800).next == second)
    #expect(at(2400).next == day)
    #expect(at(86400).next == nil)
}

@Test @MainActor func disabledWithoutPermissionRequest() {
    let session = CalendarSession()
    session.disable()
    #expect(session.state == .disabled)
}

@Test @MainActor func deniedDoesNotReadEvents() async {
    let session = CalendarSession(requestAccess: { _ in false })
    await session.enable()
    #expect(session.state == .denied)
    session.disable()
    #expect(session.state == .disabled)
}
