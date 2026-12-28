import AppKit

package enum TileFace {
    case text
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
                 face: TileFace = .text, actions: [String] = [], send: @escaping @MainActor (String) -> Bool = { _ in false }) {
        self.face = face
        self.title = title
        self.value = value
        self.stale = stale
        self.actions = stale ? [] : actions
        self.send = send
    }

    @MainActor @discardableResult
    package func perform(_ action: String) -> Bool {
        actions.contains(action) && send(action)
    }
}
