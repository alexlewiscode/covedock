import CoveCore
import SwiftUI

@MainActor @Observable
package final class WidgetInteraction {
    package init() {}
    package var remove: ((String) -> Void)?
    package var expanded: String?
    package var hovered: String?
    package var selected: String?
    package var source: String?
    package var target: String?
    private var frames: [String: CGRect] = [:]

    func record(_ id: String, frame: CGRect) { frames[id] = frame }

    package func bounds(for id: String) -> CGRect? { frames[id] }

    package func hit(_ point: CGPoint) -> String? {
        frames.first { $0.value.contains(point) }?.key
    }

    package func cancel() {
        source = nil
        target = nil
    }
}

package struct DockSurface: View {
    private let grouped: Bool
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

    package init(state: DockState, grouped: Bool = false, decorations: [String: Decoration] = [:], widgets: [String: WidgetContent] = [:], mode: SurfaceMode, vertical: Bool, appearance: Appearance,
                 interaction: WidgetInteraction, onMove: @escaping (String, String) -> Void, onDetails: @escaping (Bool) -> Void) {
        self.grouped = grouped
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
            .modifier(DockRail(enabled: mode == .islands))
    }

    package var body: some View {
        let spacing = CGFloat(appearance.spacing.rawValue)
        let stack = vertical ? AnyLayout(VStackLayout(spacing: spacing)) : AnyLayout(HStackLayout(spacing: spacing))
        GlassEffectContainer(spacing: 4) {
            ScrollViewReader { reader in
                ScrollView(vertical ? .vertical : .horizontal) {
                    stack {
                        if state.enabledIDs.isEmpty {
                            segment {
                                Text("Add items from the CoveDock menu")
                                    .foregroundStyle(contrast == .increased ? Color.primary : Color.secondary)
                            }
                        } else {
                            ForEach(groups, id: \.self) { ids in
                                let id = ids[0]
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
                                if ids.count == 1 { widget(id).id(id) } else { group(ids) }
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
                        .modifier(DockRail(enabled: mode == .islands))
                        .popover(isPresented: $details) {
                            Text("Use the CoveDock menu bar icon to position the panel or change auto-hide.")
                                .frame(width: 220).padding()
                        }
                        .onChange(of: details) { _, open in onDetails(open) }
                        .onDisappear { onDetails(false) }
                    }
                    .fixedSize()
                    .font(.body)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.automatic)
                .onChange(of: interaction.selected) { _, id in
                    if let id { reader.scrollTo(id, anchor: .center) }
                }
            }
            .padding(mode == .unified ? DockStyle.inset : 0)
            .modifier(DockRail(enabled: mode == .unified))
        }
        .padding(4)
    }

    private func move(_ id: String, by offset: Int) {
        guard let index = state.enabledIDs.firstIndex(of: id),
              state.enabledIDs.indices.contains(index + offset) else { return }
        onMove(id, state.enabledIDs[index + offset])
    }

    private var height: CGFloat { appearance.size.height }
    private var groups: [[String]] {
        CoveCore.Layout.tileGroups(state.enabledIDs, grouped: grouped, decorations: decorations)
    }

    private func group(_ ids: [String]) -> some View {
        let side = height / 2
        return segment {
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                ForEach(0..<2, id: \.self) { row in
                    GridRow {
                        ForEach(0..<2, id: \.self) { col in
                            let i = row * 2 + col
                            if ids.indices.contains(i) {
                                widget(ids[i], small: true).id(ids[i])
                            } else {
                                Color.clear.frame(width: side, height: side)
                            }
                        }
                    }
                }
            }
            .modifier(DockTile(enabled: mode == .unified))
        }
    }

    @ViewBuilder private func face(_ content: WidgetContent, small: Bool) -> some View {
        let side = small ? height / 2 : height
        switch content.face {
        case .shortcut(let icon):
            Group {
                if let icon {
                    Image(nsImage: icon).resizable().scaledToFit()
                } else {
                    Image(systemName: content.title == "Folder" ? "folder" : "questionmark.app")
                        .resizable().scaledToFit().padding(3)
                }
            }
            .padding(small ? 2 : 3)
            .frame(width: side, height: side)
        case .battery(let percent, let charging):
            ZStack {
                Circle().stroke(.secondary.opacity(0.25), lineWidth: 3)
                Circle().trim(from: 0, to: CGFloat(percent) / 100)
                    .stroke(percent <= 20 && !charging ? Color.orange : Color.green,
                            style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                HStack(spacing: 0) {
                    if charging { Image(systemName: "bolt.fill").font(.caption2) }
                    Text(String(percent)).font(.headline).monospacedDigit()
                }.lineLimit(1).minimumScaleFactor(0.7).padding(3)
            }.padding(5).frame(width: side, height: side)
        case .clock(let instant):
            VStack(spacing: 0) {
                Text(MinuteClock.text(at: instant)).font(.system(size: height * 0.41, weight: .semibold))
                    .monospacedDigit()
                Text(MinuteClock.day(at: instant)).font(.caption).foregroundStyle(.secondary)
            }.lineLimit(1).minimumScaleFactor(0.7).frame(width: height * 2.2, height: height)
        case .weather(let temperature, let days):
            HStack(spacing: 10) {
                VStack(spacing: 0) {
                    Text("\(temperature)°").font(.system(size: height * 0.43, weight: .semibold))
                    Text(content.stale ? "Cached" : "High").foregroundStyle(.secondary)
                }
                if !vertical && height > 44 && !days.isEmpty {
                    ForEach(Array(days.prefix(3).enumerated()), id: \.offset) { _, forecast in
                        VStack(spacing: 1) {
                            Text(forecast.day).foregroundStyle(.secondary)
                            Image(systemName: forecast.symbol)
                            Text("\(forecast.high)°")
                        }.frame(width: 32)
                    }
                }
            }.font(.caption).lineLimit(1).padding(.horizontal, 12).frame(height: height)
        case .playback(let track, let artist, let progress, let artwork):
            HStack(spacing: 7) {
                Group {
                    if let artwork {
                        Image(nsImage: artwork).resizable().scaledToFill()
                    } else {
                        Image(systemName: "music.note").font(.headline)
                            .frame(maxWidth: .infinity, maxHeight: .infinity).background(.indigo.gradient)
                    }
                }.frame(width: height - 12, height: height - 12).clipShape(.rect(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 1) {
                    Text(track).fontWeight(.semibold)
                    Text(artist).foregroundStyle(.secondary)
                    if let progress, progress.isFinite, (0...1).contains(progress) {
                        ProgressView(value: progress).controlSize(.mini).tint(.primary)
                    }
                }.frame(width: vertical || height == 44 ? 80 : 148, alignment: .leading)
            }.font(.caption).lineLimit(1).padding(.horizontal, 7).frame(height: height)
        case .text:
            VStack(spacing: 2) {
                Text(content.title).font(.headline)
                Text(content.value + (content.stale ? " · Stale" : "")).font(.caption).monospacedDigit()
            }.lineLimit(1).truncationMode(.middle).padding(.horizontal, 8)
                .frame(minWidth: height * 1.5, maxWidth: 168, minHeight: height, maxHeight: height)
        }
    }

    @ViewBuilder private func card(_ content: WidgetContent, small: Bool) -> some View {
        if small {
            face(content, small: true)
        } else {
            segment { face(content, small: false) }
                .modifier(DockTile(enabled: mode == .unified))
        }
    }

    private func widget(_ id: String, small: Bool = false) -> some View {
        let content = widgets[id] ?? WidgetContent(title: id)
        let summary: String
        if case .clock(let date) = content.face {
            summary = MinuteClock.text(at: date) + ", " + MinuteClock.day(at: date)
        } else {
            summary = content.value + (content.stale ? " · Stale" : "")
        }
        let active = interaction.hovered == id || interaction.source == id
        return card(content, small: small).help(content.title + " · " + summary)
        .contentShape(Rectangle())
        .overlay {
            RoundedRectangle(cornerRadius: DockStyle.tileRadius)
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
                RoundedRectangle(cornerRadius: DockStyle.tileRadius).strokeBorder(Color.accentColor, lineWidth: DockStyle.focusWidth)
                    .allowsHitTesting(false)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(content.title)
        .accessibilityValue("\(summary). Position \((state.enabledIDs.firstIndex(of: id) ?? 0) + 1) of \(state.enabledIDs.count)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(interaction.selected == id ? .isSelected : [])
        .accessibilityAction {
            if !content.perform("Open") { interaction.expanded = id }
        }
        .accessibilityAction(named: "Details") { interaction.expanded = id }
        .overlay(alignment: .topLeading) {
            if let remove = interaction.remove {
                Button { remove(id) } label: {
                    Image(systemName: "minus.circle.fill").symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .red).font(.system(size: 17))
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove " + content.title + " from dock")
            }
        }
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
