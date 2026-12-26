import Foundation

enum City: String, Codable, CaseIterable {
    case london, newYork, tokyo

    var coordinates: (Double, Double) {
        switch self {
        case .london: (51.5072, -0.1276)
        case .newYork: (40.7128, -74.0060)
        case .tokyo: (35.6762, 139.6503)
        }
    }
}

struct Forecast: Codable, Equatable {
    let city: City
    let date: String
    let highCelsius: Double
    let fetched: Date
    var attribution: String { "Weather data by Open-Meteo · CC BY 4.0" }
    var creditURL: URL { URL(string: "https://open-meteo.com/")! }
    var licenseURL: URL { URL(string: "https://creativecommons.org/licenses/by/4.0/")! }
}

@MainActor
final class ForecastSession {
    typealias Fetch = @Sendable (City) async throws -> Forecast
    private let cache: UserDefaults
    private let fetch: Fetch
    private var request: Task<Forecast, Error>?
    private var revision = UUID()
    private(set) var city: City?
    private(set) var forecast: Forecast?
    private(set) var stale = false

    var displayText: String? {
        guard let forecast else { return nil }
        let label = stale ? "Cached · " : ""
        return "\(label)\(forecast.date) · High \(forecast.highCelsius.formatted()) °C · \(forecast.attribution)"
    }

    init(cache: UserDefaults, fetch: @escaping Fetch = ForecastSession.download) {
        self.cache = cache
        self.fetch = fetch
    }

    func enable(_ choice: City) async {
        disable()
        city = choice
        if let data = cache.data(forKey: "forecast." + choice.rawValue),
           let saved = try? JSONDecoder().decode(Forecast.self, from: data),
           saved.city == choice, (0..<86400).contains(-saved.fetched.timeIntervalSinceNow) {
            forecast = saved
            if -saved.fetched.timeIntervalSinceNow < 3600 { return }
            stale = true
        }
        await refresh()
    }

    func refresh() async {
        guard let city, request == nil else { return }
        let key = revision
        let task = Task { [fetch] in
            try Task.checkCancellation()
            return try await fetch(city)
        }
        request = task
        let result = await task.result
        guard key == revision else { return }
        request = nil
        guard case .success(let value) = result, value.city == city else {
            if let forecast, -forecast.fetched.timeIntervalSinceNow >= 86400 { self.forecast = nil }
            stale = forecast != nil
            return
        }
        forecast = value
        stale = false
        cache.set(try? JSONEncoder().encode(value), forKey: "forecast." + city.rawValue)
    }

    func disable() {
        revision = UUID()
        request?.cancel()
        request = nil
        city = nil
        forecast = nil
        stale = false
    }

    deinit { request?.cancel() }

    nonisolated static func download(_ city: City) async throws -> Forecast {
        let (latitude, longitude) = city.coordinates
        var url = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        url.queryItems = [URLQueryItem(name: "latitude", value: String(latitude)),
                          URLQueryItem(name: "longitude", value: String(longitude)),
                          URLQueryItem(name: "daily", value: "temperature_2m_max"),
                          URLQueryItem(name: "timezone", value: "auto"),
                          URLQueryItem(name: "forecast_days", value: "1")]
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(from: url.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        struct Response: Decodable {
            struct Day: Decodable { let time: [String]; let temperature_2m_max: [Double] }
            let daily: Day
        }
        let day = try JSONDecoder().decode(Response.self, from: data).daily
        guard let date = day.time.first, let high = day.temperature_2m_max.first else {
            throw URLError(.cannotParseResponse)
        }
        return Forecast(city: city, date: date, highCelsius: high, fetched: Date())
    }
}
