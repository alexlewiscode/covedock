import Foundation
import Testing
@testable import CoveReminders
@testable import CoveWeather

@MainActor private final class FakeReminders: ReminderSource {
    var authorized = true
    var fail = true
    var requests = 0
    var writes = 0
    var reply: (@MainActor @Sendable ([ReminderRow]) -> Void)?
    let row = ReminderRow(id: "1", list: "selected", title: "Test")
    func request() async throws -> Bool { requests += 1; return authorized }
    func fetch(_ lists: Set<String>, receive: @escaping @MainActor @Sendable ([ReminderRow]) -> Void) {
        reply = receive
        receive([row, ReminderRow(id: "2", list: "other", title: "Other")])
    }
    func cancel() {}
    func complete(_ row: ReminderRow) throws {
        writes += 1
        if fail { throw CocoaError(.fileWriteUnknown) }
    }
}

@Test @MainActor func explicitCompletionAndFailure() async throws {
    let source = FakeReminders()
    let session = ReminderSession()
    await session.enable(lists: [], using: source)
    #expect(source.requests == 0)
    await session.enable(lists: ["selected"], using: source)
    #expect(session.rows == [source.row])
    #expect(throws: CocoaError.self) { try session.complete("2") }
    #expect(source.writes == 0)
    #expect(throws: CocoaError.self) { try session.complete("1") }
    #expect(session.rows == [source.row])
    source.fail = false
    try session.complete("1")
    source.reply?([source.row])
    #expect(session.rows.isEmpty)
}

@Test @MainActor func revocationClearsTitles() async {
    let source = FakeReminders()
    let session = ReminderSession()
    await session.enable(lists: ["selected"], using: source)
    source.authorized = false
    session.refresh()
    source.reply?([source.row])
    #expect(session.rows.isEmpty)
    #expect(throws: CocoaError.self) { try session.complete("1") }
    #expect(source.writes == 0)
}

@Test @MainActor func cachedForecastAndOfflineAttribution() async throws {
    let name = UUID().uuidString
    let store = try #require(UserDefaults(suiteName: name))
    defer { store.removePersistentDomain(forName: name) }
    let initial = ForecastSession(cache: store) { city in
        Forecast(city: city, date: "2026-01-01", highCelsius: 14, fetched: Date() - 7200)
    }
    await initial.enable(.london)
    initial.disable()
    let offline = ForecastSession(cache: store) { _ in throw URLError(.notConnectedToInternet) }
    await offline.enable(.london)
    let cached = try #require(offline.forecast)
    #expect(offline.stale)
    #expect(offline.displayText?.contains("Cached") == true)
    #expect(offline.displayText?.contains("Open-Meteo") == true)
    #expect(cached.highCelsius == 14)
    #expect(cached.attribution.contains("Open-Meteo"))
    await offline.enable(.tokyo)
    #expect(offline.forecast == nil)
}

@Test func forecastPayloadRejectsMalformedAndBoundsDailyColumns() throws {
    let decoder = JSONDecoder()
    let malformed = #"{"city":"london","date":"<huge>","highCelsius":999,"fetched":0}"#.data(using: .utf8)!
    #expect(throws: (any Error).self) { try decoder.decode(Forecast.self, from: malformed) }
    let excessive = Forecast(city: .london, date: "2026-01-01", highCelsius: 12, fetched: Date(), highsCelsius: [1, 2, 3, 4])
    #expect(excessive.highsCelsius.count == 3)
}

private actor Calls {
    var count = 0
    func start() { count += 1 }
}

@Test @MainActor func disabledWeatherRejectsLateData() async throws {
    let name = UUID().uuidString
    let store = try #require(UserDefaults(suiteName: name))
    defer { store.removePersistentDomain(forName: name) }
    let calls = Calls()
    let session = ForecastSession(cache: store) { city in
        await calls.start()
        try? await Task.sleep(for: .seconds(2))
        return Forecast(city: city, date: "2026-01-01", highCelsius: 14, fetched: Date())
    }
    let loading = Task { await session.enable(.tokyo) }
    while await calls.count == 0 { await Task.yield() }
    session.disable()
    await loading.value
    await session.refresh()
    #expect(await calls.count == 1)
    #expect(session.forecast == nil)
    #expect(store.data(forKey: "forecast.tokyo") == nil)
}

@Test @MainActor func backgroundReminderDelivery() async {
    await withCheckedContinuation { (finished: CheckedContinuation<Void, Never>) in
        let handler = LocalReminders.handler(for: ["selected"]) { rows in
            MainActor.assertIsolated()
            #expect(rows.isEmpty)
            finished.resume()
        }
        DispatchQueue.global().async { handler([]) }
    }
}
