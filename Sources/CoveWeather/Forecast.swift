import Foundation

public enum City: String, Codable, CaseIterable, Sendable {
    case london, newYork, tokyo

    var coordinates: (Double, Double) {
        switch self {
        case .london: (51.5072, -0.1276)
        case .newYork: (40.7128, -74.0060)
        case .tokyo: (35.6762, 139.6503)
        }
    }
}

public struct Forecast: Codable, Equatable, Sendable {
    private let version = 1
    public let city: City
    public let date: String
    public let highCelsius: Double
    public let fetched: Date
    public let highsCelsius: [Double]
    public var attribution: String { "Weather data by Open-Meteo · CC BY 4.0" }
    public var creditURL: URL { URL(string: "https://open-meteo.com/")! }
    public var licenseURL: URL { URL(string: "https://creativecommons.org/licenses/by/4.0/")! }
    public init(city: City, date: String, highCelsius: Double, fetched: Date, highsCelsius: [Double] = []) {
        self.city = city; self.date = date; self.highCelsius = highCelsius; self.fetched = fetched
        self.highsCelsius = Array(highsCelsius.prefix(3))
    }

    static func validDate(_ value: String) -> Bool {
        guard value.utf8.count == 10 else { return false }
        let format = Date.ISO8601FormatStyle().year().month().day()
        guard let date = try? format.parse(value) else { return false }
        return format.format(date) == value
    }

    private enum CodingKeys: String, CodingKey { case version, city, date, highCelsius, fetched, highsCelsius }
    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        guard try fields.decodeIfPresent(Int.self, forKey: .version) ?? 1 == 1 else {
            throw DecodingError.dataCorruptedError(forKey: .version, in: fields, debugDescription: "Unsupported forecast version")
        }
        city = try fields.decode(City.self, forKey: .city)
        date = try fields.decode(String.self, forKey: .date)
        highCelsius = try fields.decode(Double.self, forKey: .highCelsius)
        fetched = try fields.decode(Date.self, forKey: .fetched)
        highsCelsius = try fields.decodeIfPresent([Double].self, forKey: .highsCelsius) ?? [highCelsius]
        guard Self.validDate(date), date.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil,
              highCelsius.isFinite, (-100...100).contains(highCelsius), fetched.timeIntervalSince1970.isFinite,
              highsCelsius.count <= 3, highsCelsius.allSatisfy({ $0.isFinite && (-100...100).contains($0) }) else {
            throw DecodingError.dataCorruptedError(forKey: .date, in: fields, debugDescription: "Invalid forecast payload")
        }
    }
}

@MainActor
public final class ForecastSession {
    public typealias Fetch = @Sendable (City) async throws -> Forecast
    private let cache: UserDefaults
    private let fetch: Fetch
    private var request: Task<Forecast, Error>?
    private var revision = UUID()
    public private(set) var city: City?
    public private(set) var forecast: Forecast?
    public private(set) var stale = false

    public var displayText: String? {
        guard let forecast else { return nil }
        let label = stale ? "Cached · " : ""
        return "\(label)\(forecast.date) · High \(forecast.highCelsius.formatted()) °C · \(forecast.attribution)"
    }

    public init(cache: UserDefaults, fetch: @escaping Fetch = ForecastSession.download) {
        self.cache = cache
        self.fetch = fetch
    }

    public func enable(_ choice: City) async {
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

    public func refresh() async {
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

    public func disable() {
        revision = UUID()
        request?.cancel()
        request = nil
        city = nil
        forecast = nil
        stale = false
    }

    deinit { request?.cancel() }

    public nonisolated static func download(_ city: City) async throws -> Forecast {
        let (latitude, longitude) = city.coordinates
        var url = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        url.queryItems = [URLQueryItem(name: "latitude", value: String(latitude)),
                          URLQueryItem(name: "longitude", value: String(longitude)),
                          URLQueryItem(name: "daily", value: "temperature_2m_max"),
                          URLQueryItem(name: "timezone", value: "auto"),
                          URLQueryItem(name: "forecast_days", value: "3")]
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(from: url.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        struct Response: Decodable {
            struct Day: Decodable { let time: [String]; let temperature_2m_max: [Double] }
            let daily: Day
        }
        guard data.count <= 65_536 else { throw URLError(.dataLengthExceedsMaximum) }
        let day = try JSONDecoder().decode(Response.self, from: data).daily
        guard let date = day.time.first, let high = day.temperature_2m_max.first,
              day.time.count == day.temperature_2m_max.count, day.time.count <= 3,
              day.time.allSatisfy(Forecast.validDate),
              day.temperature_2m_max.allSatisfy({ (-100...100).contains($0) }) else {
            throw URLError(.cannotParseResponse)
        }
        return Forecast(city: city, date: date, highCelsius: high, fetched: Date(), highsCelsius: day.temperature_2m_max)
    }
}
