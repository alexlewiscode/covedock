import AppKit

package enum TileFace {
    case text
    case weather(temperature: Int, days: [ForecastColumn])
    case playback(track: String, artist: String, progress: Double?, artwork: NSImage?)
    case clock(Date)
    case battery(percent: Int, charging: Bool)
    case shortcut(NSImage?)
}

/// Host-owned presentation. Action closures are scoped to a single snapshot.
package struct WidgetContent {
    package let face: TileFace
    package let title: String
    package let value: String
    package let stale: Bool
    package let actions: [String]
    private let send: @MainActor (String) -> Bool

    package init(title: String, value: String = "No data", stale: Bool = false,
                 face: TileFace = .text, actions: [String] = [], allowStaleActions: Bool = false,
                 send: @escaping @MainActor (String) -> Bool = { _ in false }) {
        self.face = face
        self.title = title
        self.value = value
        self.stale = stale
        self.actions = stale && !allowStaleActions ? [] : actions
        self.send = send
    }

    @MainActor @discardableResult
    package func perform(_ action: String) -> Bool {
        actions.contains(action) && send(action)
    }
}

package struct ForecastColumn {
    package let day: String
    package let high: Int
    package let symbol: String

    package init(day: String, high: Int, symbol: String) {
        self.day = day
        self.high = high
        self.symbol = symbol
    }
}
