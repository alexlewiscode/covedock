import CoreGraphics

package enum DockEdge: String, CaseIterable, Codable, Sendable {
    case bottom, left, top, right

    package var vertical: Bool { self == .left || self == .right }

    // AppKit global coordinates. visibleFrame already excludes reserved system UI.
    package func frame(in visible: CGRect, size: CGSize, margin: CGFloat = 12) -> CGRect {
        let inset = max(0, min(margin, visible.width / 4, visible.height / 4))
        let area = visible.insetBy(dx: inset, dy: inset)
        let width = min(size.width, area.width)
        let height = min(size.height, area.height)
        var x = area.midX - width / 2
        var y = area.midY - height / 2
        switch self {
        case .bottom: y = area.minY
        case .top: y = area.maxY - height
        case .left: x = area.minX
        case .right: x = area.maxX - width
        }
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
