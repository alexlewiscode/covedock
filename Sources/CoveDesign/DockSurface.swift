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

@MainActor @Observable
package final class WidgetInteraction {
    package init() {}
    package var expanded: String?
    package var hovered: String?
    package var selected: String?
    package var source: String?
    package var target: String?
    private var frames: [String: CGRect] = [:]

    func record(_ id: String, frame: CGRect) { frames[id] = frame }

    package func hit(_ point: CGPoint) -> String? {
        frames.first { $0.value.insetBy(dx: -4, dy: -4).contains(point) }?.key
    }

    package func cancel() {
        source = nil
        target = nil
    }
}

package struct DockSurface: View {
    private let widgets: [String: WidgetContent]
    private let decorations: [String: Decoration]
    private let state: DockState
    private let mode: SurfaceMode
    private let appearance: Appearance
    private let vertical: Bool
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var details = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let interaction: WidgetInteraction
    private let onMove: (String, String) -> Void
    private let onDetails: (Bool) -> Void

    package init(state: DockState, decorations: [String: Decoration] = [:], widgets: [String: WidgetContent] = [:], mode: SurfaceMode, vertical: Bool, appearance: Appearance,
                 interaction: WidgetInteraction, onMove: @escaping (String, String) -> Void, onDetails: @escaping (Bool) -> Void) {
        self.interaction = interaction
        self.onMove = onMove
        self.onDetails = onDetails
        self.appearance = appearance
        self.mode = mode
        self.vertical = vertical
        self.widgets = widgets
        self.decorations = decorations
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
        let spacing = CGFloat(appearance.spacing.rawValue)
        let stack = vertical ? AnyLayout(VStackLayout(spacing: spacing)) : AnyLayout(HStackLayout(spacing: spacing))
        GlassEffectContainer(spacing: 4) {
            stack {
                segment {
                    Label("CoveDock", systemImage: "dock.rectangle")
                        .font(.headline).fixedSize()
                }
                if state.enabledIDs.isEmpty {
                    segment {
                        Text("Add items from the CoveDock menu")
                            .foregroundStyle(contrast == .increased ? Color.primary : Color.secondary)
                    }
                } else {
                    ForEach(state.enabledIDs, id: \.self) { id in
                        if let decoration = decorations[id] {
                            let length = appearance.size.height
                            if decoration == .separator {
                                Rectangle().fill(.secondary.opacity(0.55))
                                    .frame(width: vertical ? length : 1, height: vertical ? 1 : length)
                                    .accessibilityHidden(true)
                            } else {
                                Spacer(minLength: spacing)
                                    .frame(idealWidth: vertical ? nil : length, maxWidth: vertical ? nil : length * 2,
                                           idealHeight: vertical ? length : nil, maxHeight: vertical ? length * 2 : nil)
                                    .accessibilityHidden(true)
                            }
                        }
                        widget(id)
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

    private func move(_ id: String, by offset: Int) {
        guard let index = state.enabledIDs.firstIndex(of: id),
              state.enabledIDs.indices.contains(index + offset) else { return }
        onMove(id, state.enabledIDs[index + offset])
    }

    private func widget(_ id: String) -> some View {
        let content = widgets[id] ?? WidgetContent(title: id)
        let summary = content.value + (content.stale ? " · Stale" : "")
        let active = interaction.hovered == id || interaction.source == id
        return segment {
            VStack(spacing: 2) {
                Text(content.title).font(.headline)
                Text(summary).font(.caption)
            }.lineLimit(1).truncationMode(.middle)
                .frame(minWidth: appearance.size.height + 20, maxWidth: 168, minHeight: appearance.size.height).help(summary)
        }
        .contentShape(Rectangle())
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.primary.opacity(active ? 0.12 : 0))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: active)
                .allowsHitTesting(false)
        }
        .overlay { insertionMark(id) }
        .onHover { inside in
            if inside { interaction.hovered = id } else if interaction.hovered == id { interaction.hovered = nil }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
            interaction.record(id, frame: $0)
        }
        .overlay {
            if interaction.selected == id {
                RoundedRectangle(cornerRadius: 16).strokeBorder(Color.accentColor, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(content.title)
        .accessibilityValue("\(summary). Position \((state.enabledIDs.firstIndex(of: id) ?? 0) + 1) of \(state.enabledIDs.count)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(interaction.selected == id ? .isSelected : [])
        .accessibilityAction { interaction.expanded = id }
        .popover(isPresented: Binding(
            get: { interaction.expanded == id },
            set: { if !$0 && interaction.expanded == id { interaction.expanded = nil } }
        )) {
            VStack(alignment: .leading, spacing: 10) {
                Text(content.title).font(.headline)
                Text(summary)
                ForEach(content.actions, id: \.self) { action in
                    Button(action) { _ = content.perform(action) }
                }
                Button("Close") { interaction.expanded = nil }
                    .keyboardShortcut(.cancelAction)
            }
            .frame(width: 220, alignment: .leading)
            .padding()
        }
        .onChange(of: interaction.expanded == id) { _, open in
            onDetails(open || interaction.expanded != nil || details)
        }
        .accessibilityAction(named: "Move earlier") { move(id, by: -1) }
        .accessibilityAction(named: "Move later") { move(id, by: 1) }
    }

    @ViewBuilder private func insertionMark(_ id: String) -> some View {
        if let dragged = interaction.source, interaction.target == id,
           let source = state.enabledIDs.firstIndex(of: dragged),
           let destination = state.enabledIDs.firstIndex(of: id), source != destination {
            let after = destination > source
            Capsule().fill(Color.accentColor)
                .frame(width: vertical ? nil : 3, height: vertical ? 3 : nil)
                .frame(maxWidth: .infinity, maxHeight: .infinity,
                       alignment: vertical ? (after ? .bottom : .top) : (after ? .trailing : .leading))
                .allowsHitTesting(false)
        }
    }
}
