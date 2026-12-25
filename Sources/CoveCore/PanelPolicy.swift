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
        case .bottom: strip = CGRect(x: panel.minX, y: area.minY, width: panel.width, height: 6)
        case .top: strip = CGRect(x: panel.minX, y: area.maxY - 6, width: panel.width, height: 6)
        case .left: strip = CGRect(x: area.minX, y: panel.minY, width: 6, height: panel.height)
        case .right: strip = CGRect(x: area.maxX - 6, y: panel.minY, width: 6, height: panel.height)
        }
        if visible { return strip.union(panel).contains(pointer) ? nil : .dismiss }
        return strip.contains(pointer) ? .reveal : nil
    }
}
