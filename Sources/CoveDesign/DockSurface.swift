import CoveCore
import SwiftUI

package struct DockSurface: View {
    private let state: DockState

    package init(state: DockState) {
        self.state = state
    }

    package var body: some View {
        VStack(spacing: 10) {
            Label("CoveDock", systemImage: "dock.rectangle").font(.title2.bold())
            if state.enabledIDs.isEmpty {
                Text("No widgets enabled").foregroundStyle(.secondary)
            } else {
                ForEach(state.enabledIDs, id: \.self) { Text($0) }
            }
        }
        .padding(28)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .padding(24)
    }
}
