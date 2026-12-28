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

struct WidgetPicker: View {
    let settings: ExtensionSettings
    let providers: [String]
    let choose: (String) -> Void
    let close: () -> Void
    @State private var query = ""
    @FocusState private var searching: Bool
    @State private var gallery = false

    private var groups: [(String, [String])] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return [("Apps", ["Pin Application"]), ("Folders", ["Choose Folder"]), ("Widgets", providers)]
            .compactMap { title, entries in
                let matches = entries.filter {
                    term.isEmpty || title.localizedCaseInsensitiveContains(term) || $0.localizedCaseInsensitiveContains(term)
                }
                return matches.isEmpty ? nil : (title, matches)
            }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Widgets").font(.title2.bold())
                Text(String(groups.flatMap { $0.1 }.count)).foregroundStyle(.secondary)
                Spacer()
                Button("Close", systemImage: "xmark", action: close)
                    .labelStyle(.iconOnly).buttonStyle(.glass).keyboardShortcut(.cancelAction)
            }
            TextField("Search widgets", text: $query).focused($searching)
                .textFieldStyle(.roundedBorder)
            ScrollView {
                if groups.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
                ForEach(groups, id: \.0) { group in
                    VStack(alignment: .leading) {
                        Text(group.0).font(.headline).accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 132))]) {
                            ForEach(group.1, id: \.self) { id in
                                entry(id)
                            }
                        }
                    }.padding(5)
                }
            }
            Button("Browse Extension Gallery…") { gallery = true }
                .sheet(isPresented: $gallery) { GalleryView() }
        }.padding(16).onAppear { searching = true }
    }

    private func entry(_ id: String) -> some View {
        let provider = providers.contains(id)
        let visibility = settings.layout.visibility(of: id)
        let added = provider && visibility == .visible
        let status = !provider ? "Choose…" : added ? "On dock" : visibility == .disabled ? "Enable" : "Show"
        let symbol = ["Pin Application": "app.dashed", "Choose Folder": "folder.fill",
                      "Battery": "battery.75percent", "Clock": "clock", "Weather": "cloud.sun.fill",
                      "Now Playing": "music.note"][id] ?? "square.grid.2x2"
        return Button { choose(id) } label: {
            VStack {
                Image(systemName: symbol).font(.title2)
                    .frame(width: provider && id != "Battery" ? 94 : 44, height: 44)
                    .background(.quaternary, in: .rect(cornerRadius: 12))
                Text(id).font(.headline)
                Text(status).font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity).padding(.vertical, 10)
                .background(.thinMaterial, in: .rect(cornerRadius: 16))
        }.buttonStyle(.plain).disabled(added).accessibilityLabel(id + ", " + status)
    }
}
