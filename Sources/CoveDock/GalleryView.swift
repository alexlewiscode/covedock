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

    private let sections: [(String, [String])] = [
        ("Apps", ["Pin Application"]), ("Folders", ["Choose Folder"])
    ]

    private var groups: [(String, [String])] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let allSections = sections + [("Widgets", providers)]
        return allSections.compactMap { title, entries in
                let matches = entries.filter {
                    term.isEmpty || title.localizedCaseInsensitiveContains(term) || $0.localizedCaseInsensitiveContains(term)
                }
                return matches.isEmpty ? nil : (title, matches)
        }
    }

    private var resultCount: Int { groups.reduce(0) { $0 + $1.1.count } }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Add to Dock").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Text("\(resultCount) \(resultCount == 1 ? "result" : "results")")
                    .font(.caption).foregroundStyle(.secondary)
                    .accessibilityLabel("\(resultCount) results")
                Spacer()
                Button("Close", systemImage: "xmark", action: close)
                    .labelStyle(.iconOnly).buttonStyle(.glass).keyboardShortcut(.cancelAction)
                    .accessibilityLabel("Close widget picker")
            }
            TextField("Search apps, folders, and widgets", text: $query)
                .focused($searching)
                .textFieldStyle(.roundedBorder)
                .accessibilityHint("Filters the picker as you type. Press Tab to move to results.")
                .keyboardShortcut("f", modifiers: .command)
            ScrollView {
                if groups.isEmpty {
                    ContentUnavailableView.search(text: query)
                        .frame(maxWidth: .infinity, minHeight: 180)
                }
                ForEach(groups, id: \.0) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.0).font(.headline).accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 10)], spacing: 10) {
                            ForEach(group.1, id: \.self) { id in entry(id) }
                        }
                    }.padding(5)
                }
            }
            Button("Browse Extension Gallery…") { gallery = true }
                .accessibilityHint("Find compatible extensions to install. Installed extensions must be enabled here.")
                .sheet(isPresented: $gallery) { GalleryView() }
        }
        .padding(16)
        .task {
            await Task.yield()
            searching = true
        }
    }

    private func entry(_ id: String) -> some View {
        let provider = providers.contains(id)
        let visibility = settings.layout.visibility(of: id)
        let added = provider && visibility == .visible
        let status: String = {
            guard provider else { return "Available · Choose" }
            switch visibility {
            case .visible: return "On Dock"
            case .hidden: return "Installed · Show"
            case .disabled: return "Disabled · Enable"
            }
        }()
        let symbol = ["Pin Application": "app.dashed", "Choose Folder": "folder.fill",
                      "Battery": "battery.75percent", "Clock": "clock", "Weather": "cloud.sun.fill",
                      "Now Playing": "music.note"][id] ?? "square.grid.2x2"
        let widePreview = provider && id != "Battery"
        let previewWidth: CGFloat = widePreview ? 106 : 54
        let widthName = widePreview ? "Wide" : "Compact"
        return Button { choose(id) } label: {
            VStack(spacing: 7) {
                HStack(spacing: 5) {
                    Image(systemName: symbol).font(.title3)
                    if widePreview {
                        Text(id == "Clock" ? "9:41" : id == "Weather" ? "18°" : "•••")
                            .font(.caption.weight(.medium)).lineLimit(1)
                    }
                }
                .frame(width: previewWidth, height: 40)
                .background(.quaternary, in: .rect(cornerRadius: 10))
                Text("\(widthName) preview").font(.caption2).foregroundStyle(.secondary)
                Text(id).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                Label(status, systemImage: added ? "checkmark.circle.fill" : provider ? "puzzlepiece.extension" : "plus.circle")
                    .font(.caption).foregroundStyle(added ? Color.accentColor : Color.secondary)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: 106)
            .padding(.vertical, 8).padding(.horizontal, 4)
            .background(.thinMaterial, in: .rect(cornerRadius: 16))
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .disabled(added)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(id), \(widthName.lowercased()) preview, \(status)")
        .accessibilityHint(added ? "Already on the dock." : provider ? "Adds this installed widget to the dock." : "Opens a system chooser.")
    }
}
