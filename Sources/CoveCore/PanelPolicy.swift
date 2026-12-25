import CoreGraphics

package enum PanelPolicy {
    package static func display(current: UInt32?, connected: [UInt32]) -> UInt32? {
        if let current, connected.contains(current) { return current }
        return connected.first
    }

    package enum Transition: Equatable {
        case reveal, dismiss

        package var delay: Duration {
            self == .reveal ? .milliseconds(220) : .milliseconds(500)
        }
    }

    package static func transition(visible: Bool, held: Bool, pointer: CGPoint,
                                   panel: CGRect, area: CGRect, edge: DockEdge) -> Transition? {
        guard !held else { return nil }
        let strip: CGRect
        switch edge {
        case .bottom: strip = CGRect(x: panel.minX, y: area.minY, width: panel.width, height: panel.minY - area.minY + 8)
        case .top: strip = CGRect(x: panel.minX, y: panel.maxY - 8, width: panel.width, height: area.maxY - panel.maxY + 8)
        case .left: strip = CGRect(x: area.minX, y: panel.minY, width: panel.minX - area.minX + 8, height: panel.height)
        case .right: strip = CGRect(x: panel.maxX - 8, y: panel.minY, width: area.maxX - panel.maxX + 8, height: panel.height)
        }
        if visible { return strip.union(panel).contains(pointer) ? nil : .dismiss }
        return strip.contains(pointer) ? .reveal : nil
    }
}
