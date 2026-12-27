import SwiftUI

@main
struct Provider: App {
    @State private var preview = "Loading…"
    @State private var expanded = false
    @State private var enlarged = false

    var body: some Scene {
        Window("Snapshot Preview", id: "preview") {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(preview)
                        .font(.system(size: enlarged ? 34 : 22, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Toggle("Enlarge preview text", isOn: $enlarged)
                    Button(expanded ? "Hide details" : "Show details") {
                        expanded.toggle()
                    }
                    .accessibilityLabel(expanded ? "Hide snapshot details" : "Show snapshot details")
                    .accessibilityValue(expanded ? "Expanded" : "Collapsed")
                    if expanded {
                        Text("This sample shows how a longer widget description wraps across several lines. You can read the entire description even when the preview window is narrow or the text is enlarged.")
                            .font(.system(size: enlarged ? 30 : 17))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            .frame(minWidth: 320, idealWidth: 420, minHeight: 260, idealHeight: 400)
            .task {
                do {
                    let bytes = try await Example.snapshot(id: "preview", now: Int64(Date().timeIntervalSince1970))
                    let item = try JSONDecoder().decode(Snapshot.self, from: bytes)
                    preview = "\(item.title) · \(item.value)"
                } catch { preview = "Snapshot unavailable" }
            }
        }
    }
}
