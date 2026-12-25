import CoreGraphics
import CoveCore
import Testing

@Test func displayFallback() {
    #expect(PanelPolicy.display(current: 2, connected: [1, 2]) == 2)
    #expect(PanelPolicy.display(current: 2, connected: [1]) == 1)
    #expect(PanelPolicy.display(current: 1, connected: []) == nil)
}

@Test func edgeDwellAndPopover() {
    let area = CGRect(x: -100, y: 40, width: 200, height: 200)
    for edge in DockEdge.allCases {
        let panel = edge.frame(in: area, size: CGSize(width: 50, height: 50))
        func action(_ point: CGPoint, visible: Bool = false, held: Bool = false) -> PanelPolicy.Transition? {
            PanelPolicy.transition(visible: visible, held: held, pointer: point, panel: panel, area: area, edge: edge)
        }
        let strip = CGPoint(x: edge == .left ? -99 : edge == .right ? 99 : 0,
                            y: edge == .top ? 239 : edge == .bottom ? 41 : 140)
        let outside = CGPoint(x: 0, y: 140)
        #expect(action(strip) == .reveal)
        #expect(action(outside) == nil)
        #expect(action(strip, visible: true) == nil)
        #expect(action(outside, visible: true) == .dismiss)
        #expect(action(outside, visible: true, held: true) == nil)
    }
}

@Test func revealAcrossReservedDockAndGap() {
    let display = CGRect(x: 0, y: 0, width: 1512, height: 982)
    let panel = CGRect(x: 590, y: 66, width: 331, height: 69)
    for y in [0, 53, 54, 63, 66, 72] {
        #expect(PanelPolicy.transition(visible: false, held: false,
            pointer: CGPoint(x: 756, y: y), panel: panel, area: display, edge: .bottom) == .reveal)
    }
}
