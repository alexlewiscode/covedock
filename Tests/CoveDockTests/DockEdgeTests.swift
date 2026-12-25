import CoveCore
import CoreGraphics
import Testing

@Test func anchorsRespectVisibleFrames() {
    // Hidden Dock, then reserved bottom, left and right strips.
    for area in [
        CGRect(x: -1440, y: 0, width: 1440, height: 870),
        CGRect(x: -1440, y: 80, width: 1440, height: 790),
        CGRect(x: -1360, y: 0, width: 1360, height: 870),
        CGRect(x: -1440, y: 0, width: 1360, height: 870)
    ] {
        for edge in DockEdge.allCases {
            let size = edge.vertical ? CGSize(width: 120, height: 240) : CGSize(width: 240, height: 120)
            let panel = edge.frame(in: area, size: size)
            #expect(area.contains(panel))
            #expect(panel.size == size)
            if edge.vertical {
                #expect(panel.midY == area.midY)
            } else {
                #expect(panel.midX == area.midX)
            }
            switch edge {
            case .top: #expect(panel.maxY == area.maxY - 12)
            case .bottom: #expect(panel.minY == area.minY + 12)
            case .left: #expect(panel.minX == area.minX + 12)
            case .right: #expect(panel.maxX == area.maxX - 12)
            }
        }
    }
}

@Test func oversizedPanelStaysReachable() {
    let area = CGRect(x: 20, y: -300, width: 100, height: 80)
    for edge in DockEdge.allCases {
        #expect(edge.frame(in: area, size: CGSize(width: 500, height: 300)) == area.insetBy(dx: 12, dy: 12))
    }
}
