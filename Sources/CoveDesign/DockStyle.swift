import SwiftUI

extension EnvironmentValues {
    // Previews can exercise fallbacks without changing the Mac's settings.
    @Entry var previewOpaqueRail = false
    @Entry var previewStrongBorders = false
}

package struct DockRail: ViewModifier {
    @Environment(\.previewOpaqueRail) private var opaqueRail
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.previewStrongBorders) private var strongBorders
    let enabled: Bool

    package init(enabled: Bool = true) { self.enabled = enabled }

    @ViewBuilder package func body(content: Content) -> some View {
        let strong = strongBorders || contrast == .increased
        let shape = RoundedRectangle(cornerRadius: DockStyle.railRadius, style: .continuous)
        if !enabled {
            content
        } else if reduceTransparency || opaqueRail || strong {
            content
                .background(Color(nsColor: .windowBackgroundColor), in: shape)
                .overlay(shape.strokeBorder(.primary.opacity(strong ? 0.9 : 0.35),
                                            lineWidth: strong ? 2 : 1)
                    .allowsHitTesting(false))
        } else {
            content.glassEffect(.regular, in: shape)
        }
    }
}

package enum DockStyle {
    package static let railRadius: CGFloat = 24
    package static let inset: CGFloat = 6
    package static let tileRadius = railRadius - inset
    package static let focusWidth: CGFloat = 2
    package static let iconSize: CGFloat = 16
}

package struct DockTile: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.displayScale) private var scale
    @Environment(\.colorScheme) private var scheme
    @Environment(\.previewStrongBorders) private var strongBorders
    let enabled: Bool

    package init(enabled: Bool = true) { self.enabled = enabled }

    @ViewBuilder package func body(content: Content) -> some View {
        if enabled {
            let shape = RoundedRectangle(cornerRadius: DockStyle.tileRadius, style: .continuous)
            let strong = strongBorders || contrast == .increased
            content
                .background(Color.primary.opacity(scheme == .dark ? 0.095 : 0.055), in: shape)
                .overlay(shape.strokeBorder(.primary.opacity(strong ? 0.8 : 0.16),
                                            lineWidth: strong ? 1 : 1 / scale)
                    .allowsHitTesting(false))
        } else {
            content
        }
    }
}
