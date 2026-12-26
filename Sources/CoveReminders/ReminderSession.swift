import EventKit
import Foundation

struct ReminderRow: Equatable, Sendable {
    let id: String
    let list: String
    let title: String
}

@MainActor
protocol ReminderSource: AnyObject {
    var authorized: Bool { get }
    func request() async throws -> Bool
    func fetch(_ lists: Set<String>, receive: @escaping @MainActor @Sendable ([ReminderRow]) -> Void)
    func cancel()
    func complete(_ row: ReminderRow) throws
}

@MainActor
final class LocalReminders: ReminderSource {
    private let store = EKEventStore()
    private var token: Any?

    var authorized: Bool { EKEventStore.authorizationStatus(for: .reminder) == .fullAccess }
    func request() async throws -> Bool { try await store.requestFullAccessToReminders() }

    func fetch(_ lists: Set<String>, receive: @escaping @MainActor @Sendable ([ReminderRow]) -> Void) {
        let calendars = store.calendars(for: .reminder).filter { lists.contains($0.calendarIdentifier) }
        guard !calendars.isEmpty else { receive([]); return }
        let query = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: calendars)
        token = store.fetchReminders(matching: query, completion: Self.handler(for: lists, receive: receive))
    }

    // EventKit owns the callback queue. Only send immutable rows to the main actor.
    nonisolated static func handler(
        for lists: Set<String>, receive: @escaping @MainActor @Sendable ([ReminderRow]) -> Void
    ) -> @Sendable ([EKReminder]?) -> Void {
        { @Sendable reminders in
            let rows = (reminders ?? []).compactMap { item -> ReminderRow? in
                guard let list = item.calendar?.calendarIdentifier, lists.contains(list) else { return nil }
                return ReminderRow(id: item.calendarItemIdentifier, list: list, title: item.title ?? "Untitled")
            }
            Task { @MainActor in receive(rows) }
        }
    }

    func cancel() {
        if let token { store.cancelFetchRequest(token) }
        token = nil
    }

    func complete(_ row: ReminderRow) throws {
        guard authorized, let item = store.calendarItem(withIdentifier: row.id) as? EKReminder,
              item.calendar?.calendarIdentifier == row.list, item.calendar.allowsContentModifications,
              !item.isCompleted else { throw CocoaError(.fileWriteNoPermission) }
        item.isCompleted = true
        do { try store.save(item, commit: true) }
        catch {
            item.isCompleted = false
            store.reset()
            throw error
        }
    }
}

@MainActor
final class ReminderSession: NSObject {
    private var source: (any ReminderSource)?
    private var selected = Set<String>()
    private var revision = UUID()
    private(set) var rows: [ReminderRow] = []

    func enable(lists: Set<String>, using provider: any ReminderSource) async {
        disable()
        guard !lists.isEmpty else { return }
        let key = revision
        let granted = try? await provider.request()
        guard revision == key, granted == true, provider.authorized else { return }
        source = provider
        selected = lists
        NotificationCenter.default.addObserver(self, selector: #selector(changed),
                                               name: .EKEventStoreChanged, object: nil)
        refresh()
    }

    @objc nonisolated private func changed() {
        Task { @MainActor [weak self] in self?.refresh() }
    }

    func refresh() {
        guard let source, source.authorized else { disable(); return }
        revision = UUID()
        let key = revision
        source.cancel()
        source.fetch(selected) { [weak self] items in
            guard let self, self.revision == key else { return }
            guard self.source?.authorized == true else { self.disable(); return }
            self.rows = items.filter { self.selected.contains($0.list) }
        }
    }

    // Only a user action for a currently displayed row may commit a write.
    func complete(_ id: String) throws {
        guard let source, source.authorized else {
            disable()
            throw CocoaError(.fileWriteNoPermission)
        }
        guard let row = rows.first(where: { $0.id == id }) else { throw CocoaError(.fileNoSuchFile) }
        do { try source.complete(row) }
        catch {
            if !source.authorized { disable() }
            throw error
        }
        revision = UUID()
        source.cancel()
        rows.removeAll { $0.id == id }
    }

    func disable() {
        revision = UUID()
        NotificationCenter.default.removeObserver(self)
        source?.cancel()
        source = nil
        rows = []
        selected = []
    }

    isolated deinit { source?.cancel() }
}
