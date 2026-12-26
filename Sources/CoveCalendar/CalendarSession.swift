import EventKit
import Foundation

// Provider-side prototype. The host does not link EventKit or construct this session.
@MainActor
final class CalendarSession: NSObject {
    enum State: Equatable {
        case disabled, denied, unavailable, ready(Agenda)
    }

    private let requestAccess: @MainActor (EKEventStore) async throws -> Bool

    init(requestAccess: @escaping @MainActor (EKEventStore) async throws -> Bool = { store in
        try await store.requestFullAccessToEvents()
    }) {
        self.requestAccess = requestAccess
        super.init()
    }

    private var store: EKEventStore?
    private var boundary: Task<Void, Never>?
    private(set) var state = State.disabled
    var onChange: ((State) -> Void)?

    // Call only from the user's explicit enable action.
    func enable() async {
        guard store == nil else { return }
        let candidate = EKEventStore()
        store = candidate
        do {
            let allowed = try await requestAccess(candidate)
            guard store === candidate else { return }
            guard allowed else { stop(.denied); return }
        } catch {
            if store === candidate { stop(.unavailable) }
            return
        }
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(changed), name: .EKEventStoreChanged, object: candidate)
        for name in [NSNotification.Name.NSSystemTimeZoneDidChange, .NSSystemClockDidChange,
                     .NSCalendarDayChanged] {
            center.addObserver(self, selector: #selector(changed), name: name, object: nil)
        }
        refresh()
    }

    @objc nonisolated private func changed() {
        Task { @MainActor [weak self] in self?.refresh() }
    }

    private func refresh() {
        guard let store else { return }
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            stop(.denied)
            return
        }
        boundary?.cancel()
        let calendar = Calendar.autoupdatingCurrent
        let now = Date()
        let until = calendar.date(byAdding: .day, value: 7, to: calendar.startOfDay(for: now))!
        let request = store.predicateForEvents(withStart: calendar.startOfDay(for: now), end: until, calendars: nil)
        let events = store.events(matching: request).compactMap { event -> Appointment? in
            guard event.status != .canceled, let start = event.startDate, let end = event.endDate else { return nil }
            return Appointment(title: event.title ?? "Untitled", start: start, end: end, allDay: event.isAllDay)
        }
        let agenda = Agenda(events: events, now: now, calendar: calendar)
        boundary = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(max(0, agenda.refresh.timeIntervalSinceNow))) }
            catch { return }
            self?.refresh()
        }
        publish(.ready(agenda))
    }

    func disable() { stop(.disabled) }

    private func stop(_ result: State) {
        boundary?.cancel()
        boundary = nil
        NotificationCenter.default.removeObserver(self)
        store = nil
        publish(result)
    }

    private func publish(_ value: State) {
        guard value != state else { return }
        state = value
        onChange?(state)
    }

    isolated deinit { boundary?.cancel() }
}
