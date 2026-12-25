import CoveCore
import SwiftUI

package struct DockSurface: View {
    private let state: DockState

    private let vertical: Bool

    @State private var details = false
    private let onDetails: (Bool) -> Void

    package init(state: DockState, vertical: Bool, onDetails: @escaping (Bool) -> Void) {
        self.onDetails = onDetails
        self.vertical = vertical
        self.state = state
    }

    package var body: some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 16))
        layout {
            Label("CoveDock", systemImage: "dock.rectangle").font(.title2.bold())
            if state.enabledIDs.isEmpty {
                Text("No widgets enabled").foregroundStyle(.secondary)
            } else {
                ForEach(state.enabledIDs, id: \.self) { Text($0) }
            }
            Button("Panel information", systemImage: "info.circle") { details.toggle() }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .popover(isPresented: $details) {
                    Text("Use the CoveDock menu bar icon to position the panel or change auto-hide.")
                        .frame(width: 220).padding()
                }
                .onChange(of: details) { _, open in onDetails(open) }
                .onDisappear { onDetails(false) }
        }
        .padding(20)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .padding(4)
    }
}
