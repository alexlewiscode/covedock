import CoveCore
import SwiftUI

private struct Chrome: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    let enabled: Bool

    @ViewBuilder func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        if !enabled {
            content
        } else if reduceTransparency || contrast == .increased {
            content
                .background(Color(nsColor: .windowBackgroundColor), in: shape)
                .overlay(shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.9 : 0.35),
                                            lineWidth: contrast == .increased ? 2 : 1)
                    .allowsHitTesting(false))
        } else {
            content.glassEffect(.regular, in: shape)
        }
    }
}

package struct DockSurface: View {
    private let state: DockState
    private let mode: SurfaceMode
    private let vertical: Bool
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var details = false
    private let onDetails: (Bool) -> Void

    package init(state: DockState, mode: SurfaceMode, vertical: Bool, onDetails: @escaping (Bool) -> Void) {
        self.onDetails = onDetails
        self.mode = mode
        self.vertical = vertical
        self.state = state
    }

    private func segment<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(minHeight: 44)
            .padding(.horizontal, mode == .islands ? 12 : 0)
            .padding(.vertical, mode == .islands ? 4 : 0)
            .modifier(Chrome(enabled: mode == .islands))
    }

    package var body: some View {
        let stack = vertical ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        GlassEffectContainer(spacing: 4) {
            stack {
                segment {
                    Label("CoveDock", systemImage: "dock.rectangle")
                        .font(.headline).fixedSize()
                }
                if state.enabledIDs.isEmpty {
                    segment {
                        Text("No widgets enabled")
                            .foregroundStyle(contrast == .increased ? Color.primary : Color.secondary)
                    }
                } else {
                    ForEach(state.enabledIDs, id: \.self) { id in
                        segment {
                            Text(id).lineLimit(1).truncationMode(.middle)
                                .frame(maxWidth: 168).help(id).accessibilityLabel(id)
                        }
                    }
                }
                Button {
                    details.toggle()
                } label: {
                    Image(systemName: "info.circle")
                        .font(.title3)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Panel information")
                .help("Panel information")
                .padding(mode == .islands ? 4 : 0)
                .modifier(Chrome(enabled: mode == .islands))
                .popover(isPresented: $details) {
                    Text("Use the CoveDock menu bar icon to position the panel or change auto-hide.")
                        .frame(width: 220).padding()
                }
                .onChange(of: details) { _, open in onDetails(open) }
                .onDisappear { onDetails(false) }
            }
            .font(.body)
            .padding(.leading, mode == .unified ? 16 : 0)
            .padding(.trailing, mode == .unified ? (vertical ? 16 : 6) : 0)
            .padding(.vertical, mode == .unified ? 6 : 0)
            .modifier(Chrome(enabled: mode == .unified))
        }
        .padding(4)
    }
}
