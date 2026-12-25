import CoveCore
import SwiftUI

package struct DockSurface: View {
    private let state: DockState

    private let vertical: Bool

    package init(state: DockState, vertical: Bool) {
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
        }
        .padding(20)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .padding(4)
    }
}
