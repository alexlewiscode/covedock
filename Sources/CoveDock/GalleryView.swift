import CoveCore
import SwiftUI

struct GalleryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var items: [GalleryItem]?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Extension Gallery").font(.title).accessibilityAddTraits(.isHeader)
            Text("Browse offline. Links open in your browser. Installing an app and enabling its extension are separate steps.")
            if failed {
                ContentUnavailableView("Gallery unavailable", systemImage: "exclamationmark.triangle")
            } else if let items {
                if items.isEmpty {
                    ContentUnavailableView("No compatible extensions yet", systemImage: "square.grid.2x2",
                        description: Text("Reviewed listings will appear here with future CoveDock updates."))
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading) {
                            ForEach(items) { item in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(item.name).font(.headline).accessibilityAddTraits(.isHeader)
                                    Text("macOS \(item.minimumMacOS)+ · SDK \(item.sdkMajor) · \(item.license)")
                                    Text("Signing team \(item.teamID)").font(.caption)
                                    Text(item.appID + "\n" + item.extensionID).font(.caption).textSelection(.enabled)
                                    Text("Permissions").bold()
                                    Text(item.permissions)
                                    Text("Removal").bold()
                                    Text(item.removal)
                                    ForEach([("Installation guide", item.installation), ("Source", item.source),
                                             ("Support", item.support)], id: \.1) { title, value in
                                        if let url = URL(string: value) {
                                            Link(title, destination: url).accessibilityLabel(title + " for " + item.name)
                                        }
                                    }
                                }.padding(.vertical, 8)
                                Divider()
                            }
                        }
                    }
                }
            } else {
                ProgressView()
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 480, height: 480)
        .task {
            guard let url = Bundle.main.url(forResource: "listings", withExtension: "json") else {
                failed = true
                return
            }
            do {
                items = try await Task.detached {
                    try GalleryItem.compatible(in: Data(contentsOf: url))
                }.value
            } catch { failed = true }
        }
    }
}
