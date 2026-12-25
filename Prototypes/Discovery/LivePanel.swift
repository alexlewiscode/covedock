import AppKit
import SwiftUI

@MainActor
final class LivePanel {
    private var panel: NSPanel?

    var isVisible: Bool {
        panel?.isVisible ?? false
    }

    func show(_ date: Date?, stale: Bool) {
        let content = AnyView(
            LivePanelView(date: date, stale: stale)
                .frame(width: 248, height: 94)
                .padding(12)
        )

        if let panel {
            (panel.contentView as? NSHostingView<AnyView>)?.rootView = content
            panel.orderFrontRegardless()
            return
        }

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 272, height: 118),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentView = NSHostingView(rootView: content)
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hasShadow = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.center()
        panel.orderFrontRegardless()
        self.panel = panel
    }

    func hide() {
        panel?.orderOut(nil)
    }
}

private struct LivePanelView: View {
    let date: Date?
    let stale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let date {
                Text(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(date.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 38, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                    if stale {
                        Text("Stale")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(stale ? "Stale date: \(date.formatted(date: .complete, time: .shortened))" : date.formatted(date: .complete, time: .shortened))
            } else {
                Text("Unavailable")
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 28))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(date == nil ? "Date unavailable" : (stale ? "Stale date" : "Date"))
    }
}
