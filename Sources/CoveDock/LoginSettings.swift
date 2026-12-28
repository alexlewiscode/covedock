import CoveCore
import ServiceManagement
import SwiftUI

@MainActor @Observable
final class ExtensionSettings {
    var layout = Layout()
    var requestedWidget: String?
}

struct LoginSettings: View {
    let extensions: ExtensionSettings
    let providers: [String]
    let manageClock: Bool
    let refreshClock: () -> Void
    @State private var managing = false
    let change: (String, CoveCore.Layout.Visibility) -> Void
    @State private var status = SMAppService.mainApp.status
    @State private var failure: String?
    @State private var busy = false
    @State private var browsing = false

    let moveDock: (DockEdge) -> Void
    let setMode: (SurfaceMode) -> Void
    let setAutoHide: (Bool) -> Void
    private var appearance: Binding<Appearance> {
        Binding(get: { extensions.layout.appearance }, set: { preview($0) })
    }
    let preview: (Appearance) -> Void

    @State private var selection: Destination = .category(.general)
    @State private var activeTab: WidgetTab = .behaviour
    @State private var searchText = ""
    @FocusState private var searchFocused: Bool
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    private enum Category: String, CaseIterable, Identifiable {
        case general = "General"
        case appearance = "Appearance"
        case dock = "Dock"
        case extensions = "Extensions"

        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .general: "gearshape"
            case .appearance: "paintbrush.pointed"
            case .dock: "dock.rectangle"
            case .extensions: "puzzlepiece.extension"
            }
        }
    }

    private enum Destination: Hashable {
        case category(Category)
        case widget(String)
    }

    private enum WidgetTab: String, CaseIterable, Identifiable {
        case behaviour = "Behaviour"
        case visibility = "Visibility"
        var id: String { rawValue }
    }

    private var filteredCategories: [Category] {
        guard !searchText.isEmpty else { return Category.allCases }
        return Category.allCases.filter { $0.rawValue.localizedCaseInsensitiveContains(searchText) }
    }

    private var filteredProviders: [String] {
        guard !searchText.isEmpty else { return providers }
        return providers.filter { $0.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
                .navigationTitle("CoveDock")
                .toolbar {
                    ToolbarItem {
                        Button {
                            columnVisibility = .all
                            searchFocused = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                        }
                        .keyboardShortcut("f", modifiers: [.command])
                        .help("Search Settings")
                        .accessibilityLabel("Search Settings")
                    }
                }
        } detail: {
            detail
                .toolbar {
                    if case .widget = selection {
                        ToolbarItem(placement: .navigation) {
                            Button {
                                selection = .category(.extensions)
                            } label: {
                                Label("Extensions", systemImage: "chevron.left")
                            }
                            .help("Back to Extensions")
                        }
                    }
                }
        }
        .navigationSplitViewStyle(.balanced)
        .onChange(of: extensions.requestedWidget, initial: true) { _, id in
            guard let id, providers.contains(id) else { return }
            searchText = ""
            selection = .widget(id)
            activeTab = .behaviour
            extensions.requestedWidget = nil
        }
        .frame(minWidth: 760, minHeight: 540)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
    }

    private var sidebar: some View {
        VStack(spacing: 12) {
            TextField("Search settings and widgets", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .focused($searchFocused)
                .onKeyPress(.escape) {
                    if !searchText.isEmpty { searchText = ""; return .handled }
                    searchFocused = false
                    return .ignored
                }
                .padding(.horizontal, 12)
                .padding(.top, 12)

            List {
                Section("Settings") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(filteredCategories) { category in
                            let selected = selection == .category(category)
                            Button { selection = .category(category) } label: {
                                VStack(alignment: .leading, spacing: 14) {
                                    Image(systemName: category.symbol).font(.title3)
                                        .foregroundStyle(Color.accentColor)
                                    Text(category.rawValue).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                                }
                                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                                .background(selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.05),
                                            in: .rect(cornerRadius: 14))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 14)
                                        .strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 2)
                                }
                            }.buttonStyle(.plain)
                                .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }.listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0))

                }

                Section("Installed Widgets") {
                    if filteredProviders.isEmpty {
                        if providers.isEmpty && searchText.isEmpty {
                            Text("No installed widgets")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        } else if filteredCategories.isEmpty {
                            ContentUnavailableView.search(text: searchText)
                                .listRowBackground(Color.clear)
                        }
                    } else {
                        ForEach(filteredProviders, id: \.self) { id in
                            sidebarTile(title: id, symbol: widgetSymbol(for: id), destination: .widget(id))
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .background(.clear)
        }
        .background(.ultraThinMaterial)
        .frame(minWidth: 240, idealWidth: 270)
    }

    private func sidebarTile(title: String, symbol: String, destination: Destination) -> some View {
        let isSelected = selection == destination
        return Button {
            selection = destination
            if case .widget = destination { activeTab = .behaviour }
        } label: {
            HStack(spacing: 11) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.primary.opacity(0.75))
                    .frame(width: 26, height: 26)
                    .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
                Text(title)
                    .lineLimit(1)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                Spacer(minLength: 0)
                if case .widget(let id) = destination {
                    let state = extensions.layout.visibility(of: id)
                    Circle()
                        .fill(state == .visible ? Color.green : Color.secondary.opacity(0.5))
                        .frame(width: 6, height: 6)
                        .accessibilityLabel(state.rawValue)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .contentShape(RoundedRectangle(cornerRadius: 10))
            .background(isSelected ? Color.accentColor.opacity(0.11) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.85) : Color.clear, lineWidth: 1.4)
            }
        }
        .buttonStyle(.plain)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .category(.general): generalPage
        case .category(.appearance): appearancePage
        case .category(.dock): dockPage
        case .category(.extensions): extensionsPage
        case .widget(let id): widgetPage(id)
        }
    }

    private var generalPage: some View {
        settingsPage(title: "General", subtitle: "Manage CoveDock startup and app settings") {
            settingsGroup("Startup", symbol: "power") {
                Toggle("Open CoveDock at login", isOn: Binding(
                    get: { status == .enabled || status == .requiresApproval },
                    set: { enabled in
                        busy = true
                        failure = nil
                        Task { @MainActor in
                            defer {
                                status = SMAppService.mainApp.status
                                busy = false
                            }
                            do {
                                if enabled { try SMAppService.mainApp.register() }
                                else { try await SMAppService.mainApp.unregister() }
                            } catch { failure = error.localizedDescription }
                        }
                    }
                )).disabled(busy)
                if status == .requiresApproval {
                    Text("Allow CoveDock in System Settings to finish setup.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let failure { Text(failure).font(.caption).foregroundStyle(.red) }
                Divider()
                Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .disabled(busy)
            }
        }
    }

    private var appearancePage: some View {
        settingsPage(title: "Appearance", subtitle: "Choose how widgets look in the dock") {
            settingsGroup("Widget Style", symbol: "paintbrush.pointed") {
                Picker("Widget size", selection: appearance.size) {
                    Text("Standard").tag(WidgetSize.standard)
                    Text("Large").tag(WidgetSize.large)
                    Text("Extra Large").tag(WidgetSize.extraLarge)
                }
                Picker("Spacing", selection: appearance.spacing) {
                    ForEach(WidgetSpacing.allCases, id: \.self) { option in
                        Text("\(option.rawValue) pt").tag(option)
                    }
                }
                Divider()
                Button("Reset Appearance") { preview(Appearance()) }
                    .disabled(extensions.layout.appearance == Appearance())
            }
        }

    }

    private var dockPage: some View {
        settingsPage(title: "Dock", subtitle: "Your dock follows the current CoveDock placement") {
            settingsGroup("Dock Controls", symbol: "dock.rectangle") {
                Picker("Screen edge", selection: Binding(get: { extensions.layout.edge }, set: { moveDock($0) })) {
                    ForEach(DockEdge.allCases, id: \.self) { edge in
                        Text(edge.rawValue.capitalized).tag(edge)
                    }
                }.pickerStyle(.segmented)
                Toggle("Auto-hide CoveDock", isOn: Binding(get: { extensions.layout.autoHide }, set: { setAutoHide($0) }))
                    .toggleStyle(.switch)
                HStack(spacing: 12) {
                    ForEach(SurfaceMode.allCases, id: \.self) { mode in
                        let selected = mode == extensions.layout.mode
                        Button { setMode(mode) } label: {
                            VStack {
                                HStack(spacing: mode == .islands ? 9 : 3) {
                                    ForEach(["clock", "sun.max", "battery.75percent"], id: \.self) { icon in
                                        Image(systemName: icon).frame(width: 34, height: 30)
                                            .background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                                    }
                                }.padding(5)
                                    .background(.primary.opacity(mode == .unified ? 0.12 : 0), in: Capsule())
                                Text(mode.rawValue.capitalized)
                            }.frame(maxWidth: .infinity).padding(10)
                                .overlay(RoundedRectangle(cornerRadius: 14)
                                    .stroke(selected ? Color.accentColor : .secondary.opacity(0.3), lineWidth: selected ? 2 : 1))
                        }.buttonStyle(.plain)
                            .accessibilityLabel(mode.rawValue.capitalized)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            settingsGroup("Widget Layout", symbol: "rectangle.3.group") {
                Text("Choose Extensions to manage which widgets appear and their visibility.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("Manage Extensions") { selection = .category(.extensions) }
            }
        }
    }

    private var extensionsPage: some View {
        settingsPage(title: "Extensions", subtitle: "Browse and manage connected widgets") {
            settingsGroup("Extension Management", symbol: "puzzlepiece.extension") {
                Button("Browse Extensions…") { browsing = true }
                    .sheet(isPresented: $browsing) { GalleryView() }
                if manageClock {
                    Button("Manage System Extensions…") { managing = true }
                        .sheet(isPresented: $managing, onDismiss: refreshClock) {
                            VStack {
                                ExtensionBrowser().frame(width: 460, height: 280)
                                Button("Done") { managing = false }.keyboardShortcut(.defaultAction)
                            }.padding()
                        }
                }
                if providers.isEmpty {
                    ContentUnavailableView("No Connected Extensions",
                                           systemImage: "puzzlepiece.extension",
                                           description: Text("Browse available extensions to get started."))
                        .padding(.vertical, 8)
                } else {
                    Text("Select an installed widget in the sidebar to change its behaviour or visibility.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func widgetPage(_ id: String) -> some View {
        let state = extensions.layout.visibility(of: id)
        let position = extensions.layout.widgetIDs.firstIndex(of: id).map { $0 + 1 }
        return settingsPage(title: id, subtitle: "Widget settings") {
            VStack(alignment: .leading, spacing: 18) {
                Picker("Widget settings", selection: $activeTab) {
                    ForEach(WidgetTab.allCases) { tab in Text(tab.rawValue).tag(tab) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 330)

                if activeTab == .behaviour {
                    settingsGroup("Behaviour", symbol: "slider.horizontal.3") {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: widgetSymbol(for: id))
                                .font(.title2)
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 38, height: 38)
                                .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(id).font(.headline)
                                Text(state == .disabled ? "This widget is stopped." : "This widget is available to CoveDock.")
                                    .font(.callout).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(state == .disabled ? "Enable" : "Disable") {
                                change(id, state == .disabled ? .visible : .disabled)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        Divider()
                        Text("Disable stops the provider and keeps its current slot.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    settingsGroup("Visibility", symbol: "eye") {
                        LabeledContent("Current state", value: state.rawValue)
                        if let position {
                            LabeledContent("Dock position", value: "Slot \(position)")
                        } else {
                            LabeledContent("Dock position", value: "Not placed")
                        }
                        Divider()
                        HStack {
                            Text(state == .visible ? "Widget is shown in the dock." : "Widget is hidden from the dock.")
                                .font(.callout).foregroundStyle(.secondary)
                            Spacer()
                            if state != .disabled {
                                Button(state == .visible ? "Hide Widget" : "Show Widget") {
                                    change(id, state == .visible ? .hidden : .visible)
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                        Text("Hide removes a placement. Disable stops the provider and keeps its current slot.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func settingsPage<Content: View>(title: String, subtitle: String,
                                              @ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.largeTitle.weight(.bold))
                    Text(subtitle).font(.callout).foregroundStyle(.secondary)
                }
                content()
            }
            .frame(maxWidth: 540, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, 30)
            .padding(.vertical, 28)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func settingsGroup<Content: View>(_ title: String, symbol: String,
                                               @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            Label(title, systemImage: symbol)
                .font(.headline)
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        }
    }

    private func widgetSymbol(for id: String) -> String {
        let key = id.lowercased()
        if key.contains("clock") { return "clock" }
        if key.contains("weather") { return "cloud.sun" }
        if key.contains("battery") { return "battery.100" }
        if key.contains("music") || key.contains("playing") { return "music.note" }
        if key.contains("folder") { return "folder" }
        if key.hasPrefix("app:") { return "app" }
        return "square.grid.2x2"
    }
}
