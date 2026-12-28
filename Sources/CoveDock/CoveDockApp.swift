import UniformTypeIdentifiers
import AppKit
import CoveCore
import CoveDesign
import CoveRuntime
import CoveWeather
import CovePlayback
import SwiftUI

@main
struct CoveDockApp: App {
    @NSApplicationDelegateAdaptor(DockController.self) private var controller

    var body: some Scene {
        Settings { EmptyView() }
    }
}

private final class DockPanel: NSPanel {
    var interaction = WidgetInteraction()
    var ids: [String] = []
    var commit: ((String, String) -> Void)?
    var launch: ((String) -> Bool)?
    private var dragged = false
    var dragChanged: (() -> Void)?

    override func sendEvent(_ event: NSEvent) {
        // AppKit window coordinates start at the bottom. SwiftUI measures from the top.
        let location = event.locationInWindow
        let point = CGPoint(x: location.x, y: frame.height - location.y)
        switch event.type {
        case .leftMouseDown:
            if let id = interaction.hit(point) {
                if interaction.remove != nil, let bounds = interaction.bounds(for: id),
                   point.x < bounds.minX + 22, point.y < bounds.minY + 22 {
                    super.sendEvent(event)
                    return
                }
                dragged = false
                interaction.source = id
                dragChanged?()
                return
            }
        case .leftMouseDragged where interaction.source != nil:
            dragged = true
            interaction.target = interaction.hit(point)
            return
        case .leftMouseUp where interaction.source != nil:
            let source = interaction.source
            interaction.cancel()
            if let source, let destination = interaction.hit(point), destination != source {
                commit?(source, destination)
            } else if !dragged, let source, interaction.hit(point) == source {
                if event.modifierFlags.contains(.option) || launch?(source) != true {
                    interaction.expanded = source
                }
            }
            dragChanged?()
            return
        case .keyDown where !ids.isEmpty:
            if event.keyCode == 53, interaction.expanded != nil {
                interaction.expanded = nil
                return
            }
            if event.keyCode == 51, let selected = interaction.selected, let remove = interaction.remove {
                remove(selected)
                return
            }
            if [36, 49, 76].contains(event.keyCode), let selected = interaction.selected {
                if event.keyCode == 49 || launch?(selected) != true {
                    interaction.expanded = selected
                }
                return
            }
            if event.keyCode == 48 {
                let current = interaction.selected.flatMap { ids.firstIndex(of: $0) }
                let reverse = event.modifierFlags.contains(.shift)
                let index = (current ?? (reverse ? 0 : -1)) + (reverse ? -1 : 1)
                interaction.selected = ids[(index + ids.count) % ids.count]
                return
            }
            if event.modifierFlags.contains(.option), let id = interaction.selected,
               let index = ids.firstIndex(of: id), let key = event.specialKey,
               [.leftArrow, .rightArrow, .upArrow, .downArrow].contains(key) {
                let next = index + (key == .leftArrow || key == .upArrow ? -1 : 1)
                if ids.indices.contains(next) { commit?(id, ids[next]) }
                return
            }
        default: break
        }
        super.sendEvent(event)
    }

    override func resignKey() {
        if interaction.expanded == nil { interaction.selected = nil }
        super.resignKey()
    }

    override var canBecomeKey: Bool { true }
    var selectEdge: ((DockEdge) -> Void)?

    override func keyDown(with event: NSEvent) {
        switch event.specialKey {
        case .upArrow: selectEdge?(.top)
        case .downArrow: selectEdge?(.bottom)
        case .leftArrow: selectEdge?(.left)
        case .rightArrow: selectEdge?(.right)
        default: super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        if interaction.source != nil { interaction.cancel(); dragChanged?() }
        else { orderOut(nil) }
    }
}

@MainActor
private final class DockController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let testing = CommandLine.arguments.contains("--smoke-test")
    private let demo = CommandLine.arguments.contains("--demo-widgets")
    private var clock: ClockDriver?
    private var supportsClock: Bool {
        !demo && !testing && Bundle.main.bundleIdentifier == "dev.covedock.host"
            && Bundle.main.object(forInfoDictionaryKey: "CoveClockEnabled") as? Bool == true
    }
    private var minuteDriver: MinuteDriver?
    private var forecastSession: ForecastSession?
    private var weatherTask: Task<Void, Never>?
    private var musicPlayer: MusicPlayer?
    private var playbackState: PlaybackState = .disconnected
    private var trackSnapshot: PlaybackSnapshot?
    private var playbackTask: Task<Void, Never>?
    private var playbackInspected = false
    private func welcome() {
        let alert = NSAlert()
        alert.messageText = "Welcome to CoveDock"
        alert.informativeText = """
        Start empty or choose a first item. You can add or remove items later from the CoveDock menu bar icon.

        Battery listens for power changes. Folder asks you to choose one folder for read-only access. Neither option enables launch at login.
        """
        alert.addButton(withTitle: "Skip")
        alert.addButton(withTitle: "Add Battery")
        alert.addButton(withTitle: "Choose Folder…")
        NSApp.activate()
        let choice = alert.runModal()
        store.set(true, forKey: "welcome.completed")
        switch choice {
        case .alertSecondButtonReturn: toggleBattery()
        case .alertThirdButtonReturn: selectFolder()
        default: break
        }
    }

    private func addDecorations(to menu: NSMenu) {
        guard !panel.ids.isEmpty else { return }
        let group = NSMenu()
        for (index, id) in panel.ids.enumerated() {
            let item = group.addItem(withTitle: "Before item \(index + 1)", action: nil, keyEquivalent: "")
            let choices = NSMenu()
            for option in [nil] + Decoration.allCases.map({ Optional($0) }) {
                let entry = choices.addItem(withTitle: option?.rawValue.capitalized ?? "None",
                                            action: #selector(decorate(_:)), keyEquivalent: "")
                entry.target = self
                entry.representedObject = id
                entry.state = layout.decorations?[id] == option ? .on : .off
                entry.identifier = option.map { NSUserInterfaceItemIdentifier($0.rawValue) }
            }
            item.submenu = choices
        }
        menu.addItem(withTitle: "Layout", action: nil, keyEquivalent: "").submenu = group
    }

    @objc private func decorate(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, panel.ids.contains(id) else { return }
        if layout.decorations == nil { layout.decorations = [:] }
        layout.decorations?[id] = sender.identifier.flatMap { Decoration(rawValue: $0.rawValue) }
        applyPins()
    }

    private var power: PowerMonitor?
    private var folderUnavailable = false
    private var folderIcon: NSImage?

    @objc private func toggleBattery() {
        layout.setVisibility(panel.ids.contains("Battery") ? .disabled : .visible, for: "Battery")
        applyPins()
    }

    @objc private func selectFolder() {
        let picker = NSOpenPanel()
        picker.canChooseDirectories = true
        picker.canChooseFiles = false
        picker.prompt = "Choose"
        NSApp.activate()
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            layout.folderBookmark = try FolderBookmark.make(url)
            layout.setVisibility(.visible, for: "Folder")
            folderUnavailable = false
            folderIcon = nil
            applyPins()
        } catch { NSAlert(error: error).runModal() }
    }

    private func folderContent() -> WidgetContent {
        if folderIcon == nil, !folderUnavailable, let data = layout.folderBookmark {
            do {
                try FolderBookmark.access(data, renew: {
                    self.layout.folderBookmark = $0
                    if !self.testing { self.layout.save(to: self.store) }
                }, open: { url in
                    self.folderIcon = NSWorkspace.shared.icon(forFile: url.path)
                    return true
                })
            } catch { folderUnavailable = true }
        }
        return WidgetContent(title: "Folder", value: folderUnavailable ? "Choose again" : "Finder",
                      face: .shortcut(folderUnavailable ? nil : folderIcon), actions: folderUnavailable ? ["Choose Again…", "Remove"] : ["Open", "Remove"]) { [weak self] action in
            guard let self, let data = self.layout.folderBookmark else { return false }
            self.panel.interaction.expanded = nil
            switch action {
            case "Remove":
                self.folderIcon = nil
                self.layout.folderBookmark = nil
                self.layout.decorations?["Folder"] = nil
                self.layout.setVisibility(.disabled, for: "Folder")
                self.layout.widgetIDs.removeAll { $0 == "Folder" }
                self.applyPins()
            case "Choose Again…": self.selectFolder()
            default:
                do {
                    try FolderBookmark.access(data, renew: {
                        self.layout.folderBookmark = $0
                        self.layout.save(to: self.store)
                    }, open: { NSWorkspace.shared.open($0) })
                } catch {
                    self.folderUnavailable = true
                    self.place(self.edge)
                }
            }
            return true
        }
    }

    private var examples: [String] { ["Clock", "Weather", "Battery"] + (demo ? ["Now Playing"] : []) }
    private var liveProviders: [String] { ["Weather", "Now Playing"] }
    private var store: UserDefaults {
        demo ? UserDefaults(suiteName: "dev.covedock.demo")! : .standard
    }
    private let extensions = ExtensionSettings()
    private var layout: CoveCore.Layout {
        get { extensions.layout }
        set { extensions.layout = newValue }
    }
    private var settingsWindow: NSWindow?
    private var state: DockState {
        let pins = (layout.pinnedApps ?? []).map { "app:" + $0 }
        let identifiers = ((demo || testing) ? examples : (supportsClock ? ["Clock", "Battery"] : ["Battery"]) + liveProviders) + pins + (layout.folderBookmark == nil ? [] : ["Folder"])
        let catalog = ProviderCatalog(installed: identifiers.map { .init($0) })
        return catalog.state(placement: layout.widgetIDs, enabled: layout.enabledProviders ?? [])
    }
    private let panel = DockPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                  backing: .buffered, defer: false)
    private var item: NSStatusItem?
    private let quickPanel = NSPopover()

    @objc private func toggleQuickPanel(_ sender: NSStatusBarButton) {
        if quickPanel.isShown { quickPanel.performClose(nil); return }
        let menu = NSMenu()
        menu.delegate = self
        let track = musicPlayer == nil ? nil : trackSnapshot
        let state = playbackState
        let view = QuickPanel(visible: panel.isVisible, automatic: autoHide,
                              title: track?.track, artist: track?.artist,
                              playback: state.action.map { $0 == .play ? "Play" : "Pause" }) { [weak self, weak sender] command in
            guard let self else { return }
            self.quickPanel.performClose(nil)
            switch command {
            case .toggle: self.toggle()
            case .focus: self.focus()
            case .edit: self.editDock()
            case .automatic: self.toggleAutoHide()
            case .settings: self.openSettings()
            case .more:
                guard let sender else { return }
                menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.minY), in: sender)
            case .media:
                guard self.musicPlayer != nil, self.playbackState == state, let action = state.action else { return }
                self.readPlayback(action)
            }
        }
        quickPanel.behavior = .transient
        quickPanel.contentViewController = NSHostingController(rootView: view)
        quickPanel.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
    }
    private var edge = DockEdge.bottom
    private var contentSize = CGSize.zero
    private var displayFrame: CGRect?
    private var displayID: UInt32?
    private var monitors: [Any] = []
    private var autoHide = false
    private var waitingForEntry = false
    private var detailsOpen = false
    private var pending: PanelPolicy.Transition?
    private var delay: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        panel.isReleasedWhenClosed = false
        panel.acceptsMouseMovedEvents = true
        panel.isFloatingPanel = false
        panel.level = restingLevel
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenNone, .ignoresCycle]
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(spaceChanged),
            name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        panel.dragChanged = { [weak self] in self?.evaluate() }
        panel.launch = { [weak self] id in
            guard let self, self.panel.ids.contains(id) else { return false }
            if id == "Folder" { return self.folderContent().perform("Open") }
            guard id.hasPrefix("app:") else { return false }
            return self.pinnedContent(String(id.dropFirst(4))).perform("Open")
        }
        panel.commit = { [weak self] source, target in self?.reorder(source, target) }
        panel.title = "CoveDock"
        panel.selectEdge = { [weak self] in self?.place($0) }
        if !testing {
            layout = Layout.load(from: store)
            if demo && store.data(forKey: "dock.layout") == nil { layout.widgetIDs = examples }
        }
        // Legacy samples were enabled by placement. Never infer consent for real providers.
        if demo && layout.enabledProviders == nil { layout.enabledProviders = Set(layout.widgetIDs) }
        place(layout.edge)
        if testing {
            Task { await smokeTest() }
            return
        }
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName: "rectangle.bottomthird.inset.filled",
                                       accessibilityDescription: "CoveDock")
        status.button?.target = self
        status.button?.action = #selector(toggleQuickPanel(_:))
        item = status
        if !demo && Layout.needsWelcome(in: store) { welcome() }
        autoHide = layout.autoHide || CommandLine.arguments.contains("--auto-hide")
        observePointer()
        show()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector) -> NSMenuItem {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            entry.target = self
            return entry
        }
        _ = add(panel.isVisible ? "Hide CoveDock" : "Show CoveDock", #selector(toggle))
        _ = add("Edit Dock…", #selector(editDock))
        if let removedTile, layout.visibility(of: removedTile.id) == .hidden {
            _ = add("Undo Remove from Dock", #selector(restoreTile))
        }
        _ = add("Focus CoveDock (arrow keys)", #selector(focus))
        add("Auto-hide CoveDock", #selector(toggleAutoHide)).state = autoHide ? .on : .off
        menu.addItem(.separator())
        for mode in SurfaceMode.allCases {
            let entry = add(mode.rawValue.capitalized, #selector(changeMode(_:)))
            entry.representedObject = mode.rawValue
            entry.state = mode == layout.mode ? .on : .off
        }
        menu.addItem(.separator())
        for option in DockEdge.allCases {
            let entry = add(option.rawValue.capitalized, #selector(move(_:)))
            entry.representedObject = option.rawValue
            entry.state = option == edge ? .on : .off
        }
        menu.addItem(.separator())
        if demo || testing {
            for id in examples {
                let verb = panel.ids.contains(id) ? "Remove" : "Add"
                add("\(verb) \(id)", #selector(toggleWidget(_:))).representedObject = id
            }
            menu.addItem(.separator())
        }
        addDecorations(to: menu)
        _ = add("Choose Folder…", #selector(selectFolder))
        if !demo && !testing {
            _ = add(panel.ids.contains("Battery") ? "Remove Battery" : "Add Battery", #selector(toggleBattery))
        }
        _ = add("Pin Application…", #selector(chooseApplication))
        add("Group App Shortcuts", #selector(toggleGroups)).state = layout.groupShortcuts == true ? .on : .off
        for id in layout.pinnedApps ?? [] {
            add("Unpin " + id, #selector(unpin(_:))).representedObject = id
        }
        _ = add("Settings…", #selector(openSettings))
        menu.addItem(withTitle: "Quit CoveDock", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func toggleGroups() {
        layout.groupShortcuts = layout.groupShortcuts != true
        applyPins()
    }

    @objc private func chooseApplication() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.applicationBundle]
        picker.directoryURL = URL(fileURLWithPath: "/Applications")
        picker.prompt = "Pin"
        NSApp.activate()
        guard picker.runModal() == .OK, let url = picker.url,
              let id = Bundle(url: url)?.bundleIdentifier else { return }
        layout.pin(id)
        applyPins()
    }

    @objc private func unpin(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        layout.unpin(id)
        applyPins()
    }

    private func applyPins() {
        if !testing { layout.save(to: store) }
        place(edge)
        show()
    }

    private func pinnedContent(_ id: String) -> WidgetContent {
        let url = PinnedApplication.resolve(id)
        let title = url?.deletingPathExtension().lastPathComponent ?? id
        return WidgetContent(title: title, value: url == nil ? "Missing" : "Application",
                             face: .shortcut(url.map { NSWorkspace.shared.icon(forFile: $0.path) }),
                             actions: [url == nil ? "Try Again" : "Open", "Unpin"]) { [weak self] action in
            guard let self, self.panel.ids.contains("app:" + id) else { return false }
            self.panel.interaction.expanded = nil
            if action == "Unpin" {
                self.layout.unpin(id)
                self.applyPins()
            } else if action == "Try Again" {
                self.place(self.edge)
            } else {
                Task { @MainActor in
                    do { try await PinnedApplication.launch(id) }
                    catch {
                        self.place(self.edge)
                        guard PinnedApplication.resolve(id) != nil else { return }
                        let alert = NSAlert(error: error)
                        alert.runModal()
                    }
                }
            }
            return true
        }
    }

    @objc private func toggleWidget(_ sender: NSMenuItem) {
        guard demo || testing, let id = sender.representedObject as? String,
              examples.contains(id) else { return }
        changeVisibility(id, panel.ids.contains(id) ? .disabled : .visible)
        focus()
        panel.interaction.selected = panel.ids.contains(id) ? id : panel.ids.first
    }

    private func changeVisibility(_ id: String, _ value: CoveCore.Layout.Visibility) {
        guard ((demo || testing) && examples.contains(id)) || (supportsClock && id == "Clock") || (!demo && !testing && (id == "Battery" || liveProviders.contains(id))) else { return }
        layout.setVisibility(value, for: id)
        if !testing { layout.save(to: store) }
        place(edge)
        show()
    }

    @objc private func changeMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = SurfaceMode(rawValue: raw) else { return }
        setMode(mode)
    }

    private func setMode(_ mode: SurfaceMode) {
        layout.mode = mode
        if !testing { layout.save(to: store) }
        detailsOpen = false
        place(edge)
        show()
    }

    private func reorder(_ source: String, _ target: String) {
        guard layout.move(source, to: target, visible: panel.ids) else { return }
        if !testing { layout.save(to: store) }
        updateSurface()
    }

    private func updateSurface() {
        guard let host = panel.contentView?.subviews.first as? NSHostingView<DockSurface> else { return }
        host.rootView = surface()
        let size = NSHostingView(rootView: host.rootView).fittingSize
        if size != contentSize {
            contentSize = size
            reposition()
        }
    }

    private func readPlayback(_ action: PlaybackAction?) {
        guard playbackTask == nil, let player = musicPlayer else { return }
        playbackTask = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let state: PlaybackState
            if let action { state = await player.perform(action) }
            else { state = await player.inspect() }
            guard !Task.isCancelled else { return }
            let track = state == .paused || state == .playing ? await player.snapshot() : nil
            guard !Task.isCancelled, let self, self.musicPlayer === player else { return }
            self.playbackState = state
            self.trackSnapshot = track
            self.playbackInspected = true
            self.playbackTask = nil
            self.updateSurface()
        }
    }

    private func surface() -> DockSurface {
        let snapshot = state
        panel.ids = snapshot.enabledIDs
        var widgets: [String: WidgetContent] = [:]
        if panel.ids.contains("Folder") { widgets["Folder"] = folderContent() }
        if !demo && !testing && panel.ids.contains("Battery") {
            if power == nil {
                power = PowerMonitor { [weak self] in
                    self?.updateSurface()
                }
            }
            let battery = BatteryReading.current()
            widgets["Battery"] = WidgetContent(title: "Battery", value: BatteryReading.label(battery),
                face: battery.map { .battery(percent: $0.percent, charging: $0.charging) } ?? .text)
        } else { power = nil }
        if supportsClock && panel.ids.contains("Clock") {
            if clock == nil {
                clock = ClockDriver { [weak self] in
                    self?.updateSurface()
                }
            }
            widgets["Clock"] = WidgetContent(title: "Clock", value: clock?.value ?? "Unavailable",
                                             face: clock?.instant.map(TileFace.clock) ?? .text, actions: ["Refresh", "Settings…"]) { [weak self] action in
                guard let self, let clock = self.clock else { return false }
                self.panel.interaction.expanded = nil
                if action == "Refresh" { clock.refresh() } else { self.openClockSettings() }
                return true
            }
        } else { clock = nil }
        if demo || testing {
            if demo && panel.ids.contains("Clock") {
                if minuteDriver == nil {
                    minuteDriver = MinuteDriver { [weak self] in
                        self?.updateSurface()
                    }
                }
            } else { minuteDriver = nil }
            let now = Date()
            widgets["Clock"] = WidgetContent(title: "Clock", value: MinuteClock.text(at: now), face: .clock(now), actions: ["Settings…"]) { [weak self] _ in
                guard let self, self.panel.ids.contains("Clock") else { return false }
                self.panel.interaction.expanded = nil
                self.openClockSettings()
                return true
            }
            if testing && layout.groupShortcuts == true {
                widgets["Battery"] = WidgetContent(title: "Battery", value: "57% · Charging",
                    face: .battery(percent: 57, charging: true))
            }
            widgets["Weather"] = WidgetContent(title: "Weather", value: "18 °C", stale: true,
                face: .weather(temperature: 18, days: [
                    .init(day: "Thu", high: 20, symbol: "cloud.sun"),
                    .init(day: "Fri", high: 17, symbol: "cloud.rain"),
                    .init(day: "Sat", high: 22, symbol: "sun.max")
                ]))
            widgets["Now Playing"] = WidgetContent(title: "Now Playing", value: "Tidal · West Pier · Paused",
                face: .playback(track: "Tidal", artist: "West Pier", progress: 0.4, artwork: nil))
        }
        if !demo && !testing && panel.ids.contains("Weather") {
            if forecastSession == nil {
                let session = ForecastSession(cache: store)
                forecastSession = session
                weatherTask = Task { [weak self] in
                    guard !Task.isCancelled else { return }
                    await session.enable(.london)
                    guard !Task.isCancelled else { return }
                    self?.updateSurface()
                }
            }
            if let forecast = forecastSession?.forecast {
                let high = Int(forecast.highCelsius.rounded())
                let formatter = DateFormatter()
                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                formatter.setLocalizedDateFormatFromTemplate("EEE")
                let start = Date.ISO8601FormatStyle().year().month().day()
                let columns = forecast.highsCelsius.enumerated().compactMap { index, value -> ForecastColumn? in
                    guard let base = try? start.parse(forecast.date) else { return nil }
                    let day = formatter.string(from: base.addingTimeInterval(Double(index) * 86400))
                    return ForecastColumn(day: day, high: Int(value.rounded()), symbol: "thermometer.medium")
                }
                let stale = forecastSession?.stale ?? false
                widgets["Weather"] = WidgetContent(title: "Weather", value: "London · \(high) °C high · \(forecast.date) · \(forecast.attribution)", stale: stale,
                    face: .weather(temperature: high, days: columns), actions: ["Refresh", "Attribution"], allowStaleActions: true) { [weak self] action in
                        guard let self, let session = self.forecastSession else { return false }
                        if action == "Refresh" {
                            Task { await session.refresh(); self.updateSurface() }
                            return true
                        }
                        NSWorkspace.shared.open(forecast.creditURL)
                        return true
                    }
            } else {
                widgets["Weather"] = WidgetContent(title: "Weather", value: forecastSession?.city == nil ? "Loading London forecast" : "Forecast unavailable",
                    actions: forecastSession?.city == nil ? [] : ["Retry"]) { [weak self] _ in
                        guard let self, let session = self.forecastSession else { return false }
                        Task { await session.refresh(); self.updateSurface() }; return true
                    }
            }
        } else {
            weatherTask?.cancel(); weatherTask = nil
            forecastSession?.disable(); forecastSession = nil
        }
        if !demo && !testing && panel.ids.contains("Now Playing") {
            if musicPlayer == nil { musicPlayer = MusicPlayer() }
            let current = playbackState
            let label: String
            switch current {
            case .playing: label = "Playing"
            case .paused: label = "Paused"
            case .stopped: label = "Stopped"
            case .denied: label = "Access denied"
            case .disconnected: label = "Music not running"
            case .unavailable: label = "Unavailable"
            }
            let actionName = current.action.map { $0 == .play ? "Play" : "Pause" }
            let track = trackSnapshot
            let artwork = track?.artwork.flatMap(NSImage.init(data:))
            let summary = track.map { "\($0.track) · \($0.artist) · \(label)" } ?? label
            widgets["Now Playing"] = WidgetContent(title: "Now Playing", value: summary,
                face: .playback(track: track?.track ?? "Apple Music", artist: track?.artist ?? label,
                               progress: track?.progress, artwork: artwork),
                actions: (actionName.map { [$0] } ?? []) + ["Refresh"]) { [weak self] action in
                    guard let self, self.playbackTask == nil, self.musicPlayer != nil,
                          self.playbackState == current else { return false }
                    self.readPlayback(action == "Refresh" ? nil : current.action)
                    return true
                }
            if !playbackInspected { readPlayback(nil) }
        } else {
            playbackTask?.cancel(); playbackTask = nil
            musicPlayer = nil
            playbackState = .disconnected
            trackSnapshot = nil
            playbackInspected = false
        }
        for id in layout.pinnedApps ?? [] where panel.ids.contains("app:" + id) {
            widgets["app:" + id] = pinnedContent(id)
        }
        return DockSurface(state: snapshot, grouped: layout.groupShortcuts == true, decorations: layout.decorations ?? [:], widgets: widgets, mode: layout.mode, vertical: edge.vertical, appearance: layout.appearance,
            interaction: panel.interaction, onMove: { [weak self] source, target in
                self?.reorder(source, target)
            }, onDetails: { [weak self] open in
                self?.detailsOpen = open
                self?.evaluate()
            })
    }

    private func place(_ selection: DockEdge) {
        if !testing && selection != layout.edge {
            layout.edge = selection
            layout.save(to: store)
        }
        edge = selection
        detailsOpen = false
        panel.interaction = WidgetInteraction()
        configureEditing()
        let view = NSHostingView(rootView: surface())
        contentSize = view.fittingSize
        view.sizingOptions = []
        let container = NSView(frame: CGRect(origin: .zero, size: contentSize))
        view.frame = container.bounds
        view.autoresizingMask = [.width, .height]
        container.addSubview(view)
        panel.contentView = container
        reposition()
    }

    private func reposition() {
        let screens = NSScreen.screens
        func number(_ screen: NSScreen) -> UInt32? {
            (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
        }
        guard let id = PanelPolicy.display(current: displayID ?? NSScreen.main.flatMap(number),
                                           connected: screens.compactMap(number)),
              let screen = screens.first(where: { number($0) == id }),
              panel.contentView != nil else { displayFrame = nil; schedule(nil); return }
        displayFrame = screen.frame
        displayID = id
        panel.setFrame(edge.frame(in: screen.visibleFrame, size: contentSize), display: true)
        pickerWindow?.setFrame(edge.pickerFrame(in: screen.visibleFrame, dock: panel.frame), display: true)
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { spaceChanged() }

    @objc private func spaceChanged() {
        schedule(nil)
        reposition()
        evaluate()
    }

    @objc private func toggleAutoHide() {
        switchAutoHide()
        layout.autoHide = autoHide
        layout.save(to: store)
    }

    private var removedTile: (id: String, index: Int)?

    private func configureEditing() {
        panel.interaction.remove = nil
        guard pickerWindow != nil else { return }
        panel.interaction.remove = { [weak self] id in
            guard let self, let index = self.layout.widgetIDs.firstIndex(of: id) else { return }
            self.removedTile = (id, index)
            self.layout.setVisibility(.hidden, for: id)
            self.applyPins()
        }
    }

    @objc private func restoreTile() {
        guard let removedTile else { return }
        self.removedTile = nil
        guard layout.visibility(of: removedTile.id) == .hidden else { return }
        layout.widgetIDs.insert(removedTile.id, at: min(removedTile.index, layout.widgetIDs.count))
        applyPins()
    }

    private var pickerWindow: NSPanel?
    private var dismissal: NSObjectProtocol?
    private var choosing = false

    @objc private func editDock() {
        raiseRail()
        if let pickerWindow { pickerWindow.makeKeyAndOrderFront(nil); return }
        let providers = demo || testing ? examples : ["Battery"] + (supportsClock ? ["Clock"] : []) + liveProviders
        let view = WidgetPicker(settings: extensions, providers: providers, choose: { [weak self] id in
            guard let self else { return }
            self.choosing = true
            defer {
                self.choosing = false
                self.pickerWindow?.makeKeyAndOrderFront(nil)
            }
            switch id {
            case "Pin Application": self.chooseApplication()
            case "Choose Folder": self.selectFolder()
            case "Battery": self.toggleBattery()
            default: self.changeVisibility(id, .visible)
            }
        }, close: { [weak self] in self?.closePicker() })
        let window = NSPanel(contentRect: .zero, styleMask: [.titled, .fullSizeContentView],
                             backing: .buffered, defer: false)
        window.collectionBehavior = [.fullScreenNone, .ignoresCycle]
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.hidesOnDeactivate = false
        let host = NSHostingView(rootView: view.background(.regularMaterial))
        host.sizingOptions = []
        window.contentView = host
        pickerWindow = window
        configureEditing()
        panel.addChildWindow(window, ordered: .above)
        reposition()
        dismissal = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification,
            object: window, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.choosing, let picker = self.pickerWindow,
                      !picker.isKeyWindow, !self.panel.isKeyWindow, picker.attachedSheet == nil else { return }
                self.closePicker()
            }
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        evaluate()
    }

    private func closePicker() {
        if let dismissal { NotificationCenter.default.removeObserver(dismissal) }
        dismissal = nil
        guard let window = pickerWindow else { return }
        pickerWindow = nil
        configureEditing()
        panel.removeChildWindow(window)
        window.orderOut(nil)
        evaluate()
    }

    private func openClockSettings() {
        extensions.requestedWidget = "Clock"
        openSettings()
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let settings = LoginSettings(extensions: extensions, providers: demo ? examples : ["Battery"] + (supportsClock ? ["Clock"] : []) + liveProviders,
                manageClock: supportsClock, refreshClock: { [weak self] in self?.clock?.refresh() },
                change: { [weak self] in self?.changeVisibility($0, $1) },
                moveDock: { [weak self] edge in self?.place(edge); self?.show() },
                setMode: { [weak self] mode in self?.setMode(mode) },
                setAutoHide: { [weak self] enabled in
                    guard let self, self.autoHide != enabled else { return }
                    self.toggleAutoHide()
                }) { [weak self] value in
                guard let self else { return }
                self.layout.appearance = value
                if !self.testing { self.layout.save(to: self.store) }
                self.place(self.edge)
                self.show()
            }
            let window = NSWindow(contentViewController: NSHostingController(rootView: settings))
            window.styleMask.insert(.resizable)
            window.setContentSize(NSSize(width: 960, height: 660))
            window.title = "CoveDock Settings"
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private func switchAutoHide() {
        waitingForEntry = false
        autoHide.toggle()
        schedule(nil)
        if autoHide { evaluate() } else { panel.level = restingLevel; show() }
    }

    // Let WindowServer occlude just the overlapping part of the rail.
    private let restingLevel = NSWindow.Level(rawValue: NSWindow.Level.normal.rawValue - 1)

    private func observePointer() {
        if let local = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved, handler: { [weak self] event in
            self?.evaluate()
            return event
        }) { monitors.append(local) }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved, handler: { [weak self] _ in
            self?.evaluate()
        }) { monitors.append(global) }
    }

    private func evaluate() {
        guard let displayFrame, panel.isOnActiveSpace || !panel.isVisible,
              autoHide || panel.isVisible else { schedule(nil); return }
        if waitingForEntry {
            if !panel.isVisible || panel.frame.contains(NSEvent.mouseLocation) { waitingForEntry = false }
            else { schedule(nil); return }
        }
        schedule(PanelPolicy.transition(visible: panel.isVisible && (autoHide || panel.level == .floating), held: pickerWindow != nil || detailsOpen || panel.isKeyWindow || panel.interaction.source != nil,
            pointer: NSEvent.mouseLocation, panel: panel.frame, area: displayFrame, edge: edge))
    }

    private func schedule(_ action: PanelPolicy.Transition?) {
        guard action != pending else { return }
        delay?.cancel()
        delay = nil
        pending = action
        guard let action else { return }
        delay = Task { [weak self] in
            do { try await Task.sleep(for: action.delay) } catch { return }
            guard let self, self.pending == action else { return }
            self.pending = nil
            if action == .reveal {
                self.raiseRail(animated: true)
            } else if self.autoHide {
                self.panel.orderOut(nil)
            } else {
                self.panel.level = self.restingLevel
            }
        }
    }

    private func raiseRail(animated: Bool = false) {
        panel.level = .floating
        show(animated: animated)
    }

    private func show(animated: Bool = false) {
        reposition()
        let fade = animated && !panel.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.alphaValue = fade ? 0 : 1
        panel.orderFrontRegardless()
        if fade {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.14
                panel.animator().alphaValue = 1
            }
        }
        evaluate()
    }

    @objc private func toggle() {
        schedule(nil)
        waitingForEntry = autoHide && !panel.isVisible
        if panel.isVisible { panel.orderOut(nil) } else { raiseRail() }
    }

    @objc private func focus() {
        raiseRail()
        panel.makeKey()
        evaluate()
    }

    @objc private func move(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let option = DockEdge(rawValue: raw) else { return }
        place(option)
        show()
    }

    private func smokeTest() async {
        let workspace = NSWorkspace.shared
        let before = workspace.frontmostApplication?.processIdentifier
        precondition(before != nil && state.enabledIDs.isEmpty)
        precondition(panel.level == restingLevel)
        precondition(panel.collectionBehavior.contains(.fullScreenNone))
        precondition(!panel.collectionBehavior.contains(.fullScreenAuxiliary))
        raiseRail()
        precondition(panel.level == .floating)
        schedule(.dismiss)
        try? await Task.sleep(for: .milliseconds(650))
        precondition(panel.isVisible && panel.level == restingLevel)
        print("PASS: raised rail returns behind ordinary windows")
        for cycle in 0..<3 {
            layout.mode = cycle == 1 ? .islands : .unified
            for option in DockEdge.allCases {
                place(option)
                show()
                try? await Task.sleep(for: .milliseconds(50))
                precondition(panel.isVisible && !panel.isKeyWindow)
                precondition(NSApp.windows.filter { $0 is DockPanel }.count == 1)
                precondition(panel.screen?.visibleFrame.contains(panel.frame) == true && !panel.frame.isEmpty)
                let visible = panel.screen!.visibleFrame
                let expected = option.frame(in: visible, size: panel.frame.size)
                if cycle == 0 { print(option.rawValue, panel.frame, visible) }
                precondition(abs(panel.frame.minX - expected.minX) <= 1 && abs(panel.frame.minY - expected.minY) <= 1)
                toggle()
                precondition(!panel.isVisible)
            }
        }
        focus()
        precondition(panel.isKeyWindow)
        func sendKey(_ key: UInt32, code: UInt16, flags: NSEvent.ModifierFlags = []) {
            let characters = String(UnicodeScalar(key)!)
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                context: nil, characters: characters, charactersIgnoringModifiers: characters,
                isARepeat: false, keyCode: code)!
            panel.sendEvent(event)
        }
        sendKey(UInt32(NSEvent.SpecialKey.upArrow.rawValue), code: 126)
        precondition(edge == .top && panel.isKeyWindow)
        sendKey(27, code: 53)
        precondition(!panel.isVisible && !panel.isKeyWindow)
        precondition(before == workspace.frontmostApplication?.processIdentifier)
        print("PASS: empty host, 12 show/hide cycles, four edges, keyboard focus and dismissal")
        // Exercise the real delays without moving the user’s pointer.
        autoHide = true
        schedule(.reveal)
        try? await Task.sleep(for: .milliseconds(40))
        schedule(nil)
        try? await Task.sleep(for: .milliseconds(250))
        precondition(!panel.isVisible)
        schedule(.reveal)
        try? await Task.sleep(for: .milliseconds(320))
        precondition(panel.isVisible)
        schedule(.dismiss)
        detailsOpen = true
        evaluate()
        try? await Task.sleep(for: .milliseconds(600))
        precondition(panel.isVisible)
        detailsOpen = false
        schedule(.dismiss)
        try? await Task.sleep(for: .milliseconds(600))
        precondition(!panel.isVisible)
        let menu = NSMenu()
        menuNeedsUpdate(menu)
        precondition(menu.items.first?.title == "Show CoveDock")
        menu.performActionForItem(at: 0)
        try? await Task.sleep(for: .milliseconds(650))
        precondition(panel.isVisible)
        toggle()
        autoHide = false
        print("PASS: hidden panel recovered through menu")
        print("PASS: cancelled dwell, reveal, held dismissal and delayed hide")
        let entry = NSMenuItem()
        entry.representedObject = examples[0]
        toggleWidget(entry)
        precondition(panel.ids == [examples[0]])
        sendKey(13, code: 36)
        precondition(panel.interaction.expanded == examples[0])
        sendKey(27, code: 53)
        precondition(panel.interaction.expanded == nil && panel.isVisible)
        toggleWidget(entry)
        precondition(panel.ids.isEmpty)
        print("PASS: sample add, keyboard expansion, dismissal and removal")
        layout.widgetIDs = examples
        layout.enabledProviders = Set(examples)
        place(.bottom)
        let baseline = panel.frame.size
        layout.appearance.size = .extraLarge
        layout.appearance.spacing = .roomy
        place(.bottom)
        precondition(panel.frame.height > baseline.height && panel.frame.width > baseline.width)
        layout.appearance = Appearance()
        place(.bottom)
        precondition(panel.frame.size == baseline && panel.ids == examples)
        print("PASS: appearance resize and reset")
        for side in [DockEdge.bottom, .left] {
            layout.decorations = nil
            place(side)
            let plain = panel.frame.size
            layout.decorations = ["Weather": .separator, "Battery": .spacer]
            place(side)
            let decorated = panel.frame.size
            precondition(side.vertical ? decorated.height > plain.height : decorated.width > plain.width)
            layout.appearance.size = .extraLarge
            place(side)
            precondition(panel.ids == examples && power == nil && minuteDriver == nil)
            precondition(panel.screen?.visibleFrame.contains(panel.frame) == true)
            layout.appearance = Appearance()
        }
        print("PASS: host decorations on both axes with unchanged widget list")
        for mode in SurfaceMode.allCases {
            layout.mode = mode
            for side in [DockEdge.bottom, .left] {
                place(side)
                focus()
                let frame = panel.frame
                let original = panel.ids
                sendKey(9, code: 48)
                sendKey(UInt32(NSEvent.SpecialKey.rightArrow.rawValue), code: 124, flags: .option)
                precondition(panel.ids == [original[1], original[0], original[2]])
                for i in 0..<12 {
                    panel.interaction.hovered = i.isMultiple(of: 2) ? panel.ids[1] : nil
                    try? await Task.sleep(for: .milliseconds(16))
                    precondition(panel.frame == frame)
                }
                panel.orderOut(nil)
            }
        }
        print("PASS: keyboard reorder and stable hover bounds on both axes and modes")
        for mode in SurfaceMode.allCases {
            for side in DockEdge.allCases {
                for count in [1, 5, 15] {
                    layout = Layout()
                    layout.mode = mode
                    layout.appearance.size = .extraLarge
                    for i in 0..<count { layout.pin("dev.covedock.fixture.\(i)") }
                    place(side)
                    focus()
                    // Force overflow even on a large desktop.
                    let area = CGRect(origin: panel.frame.origin, size: CGSize(width: 350, height: 350))
                    panel.setFrame(side.frame(in: area, size: contentSize), display: true)
                    try? await Task.sleep(for: .milliseconds(50))
                    // External activation clears selection in resignKey. Restart this
                    // gesture only if focus was interrupted during the scroll.
                    for _ in 0..<3 {
                        panel.makeKey()
                        precondition(panel.isKeyWindow)
                        sendKey(9, code: 48, flags: .shift)
                        try? await Task.sleep(for: .milliseconds(150))
                        if panel.isKeyWindow || panel.interaction.selected != nil { break }
                    }
                    let last = panel.ids.last!
                    let rect = panel.interaction.bounds(for: last) ?? .zero
                    let center = CGPoint(x: rect.midX, y: rect.midY)
                    if panel.ids.count != count || panel.interaction.selected != last {
                        print("Focus mismatch", mode, side, count, panel.ids.count, panel.interaction.selected ?? "nil", panel.isKeyWindow, NSApp.isActive)
                    }
                    precondition(panel.ids.count == count && panel.interaction.selected == last)
                    precondition(!rect.isEmpty && panel.contentView!.bounds.contains(center)
                        && panel.interaction.hit(center) == last, "Overflow \(mode) \(side) \(count) \(rect) \(panel.frame)")
                    panel.orderOut(nil)
                }
            }
        }
        print("PASS: focus and hit testing for 1, 5 and 15 pins on every edge and both modes")
        layout = Layout()
        layout.appearance.size = .extraLarge
        layout.groupShortcuts = true
        layout.setVisibility(.visible, for: "Clock")
        for app in ["com.apple.Safari", "com.apple.Music", "com.apple.finder", "com.apple.calculator"] {
            layout.pin(app)
        }
        layout.setVisibility(.visible, for: "Battery")
        for side in [DockEdge.bottom, .right] {
            place(side)
            focus()
            try? await Task.sleep(for: .milliseconds(150))
            for id in panel.ids where id.hasPrefix("app:") {
                let frame = panel.interaction.bounds(for: id) ?? .zero
                precondition(frame.width == 30 && frame.height == 30)
                precondition(panel.interaction.hit(CGPoint(x: frame.midX, y: frame.midY)) == id)
                panel.interaction.selected = id
                sendKey(32, code: 49)
                precondition(panel.interaction.expanded == id)
                sendKey(27, code: 53)
            }
            precondition(power == nil && minuteDriver == nil && clock == nil)
            panel.orderOut(nil)
        }
        print("PASS: grouped shortcut hit targets and Space details on both axes")
        layout = Layout()
        for side in DockEdge.allCases {
            place(side)
            editDock()
            try? await Task.sleep(for: .milliseconds(150))
            guard let pickerWindow else { preconditionFailure("Missing picker") }
            precondition(pickerWindow.collectionBehavior.contains(.fullScreenNone))
            precondition(panel.isVisible && pickerWindow.isVisible)
            precondition(!panel.frame.intersects(pickerWindow.frame))
            precondition(panel.screen?.visibleFrame.contains(pickerWindow.frame) == true)
            changeVisibility("Weather", .visible)
            precondition(pickerWindow.isVisible && panel.ids == ["Weather"])
            panel.interaction.selected = "Weather"
            sendKey(127, code: 51)
            precondition(panel.ids.isEmpty && layout.visibility(of: "Weather") == .hidden)
            restoreTile()
            precondition(panel.ids == ["Weather"])
            changeVisibility("Weather", .disabled)
            closePicker()
            precondition(panel.interaction.remove == nil)
            precondition(power == nil && minuteDriver == nil && clock == nil)
        }
        print("PASS: inward picker, removal and undo on every edge")
        openSettings()
        let first = settingsWindow
        precondition(first?.isVisible == true && first?.styleMask.contains(.resizable) == true)
        first?.setContentSize(NSSize(width: 780, height: 565))
        first?.close()
        openSettings()
        precondition(first === settingsWindow && first?.isVisible == true)
        first?.close()
        print("PASS: resizable Settings reuses the same window")
        NSApp.terminate(nil)
    }
}

private struct QuickPanel: View {
    enum Command: Hashable { case toggle, focus, edit, automatic, settings, more, media }
    let visible: Bool
    let automatic: Bool
    let title: String?
    let artist: String?
    let playback: String?
    let perform: (Command) -> Void
    @FocusState private var focused: Command?

    private var commands: [Command] {
        let tiles: [Command] = [.toggle, .focus, .edit, .automatic, .settings, .more]
        return title != nil && playback != nil ? [.media] + tiles : tiles
    }

    var body: some View {
        VStack(spacing: 10) {
            if let title {
                HStack {
                    Image(systemName: "music.note").font(.title2)
                    VStack(alignment: .leading) {
                        Text(title).bold()
                        Text(artist ?? "").foregroundStyle(.secondary)
                    }.lineLimit(1)
                    Spacer()
                    if let playback { Button(playback) { perform(.media) }.focusable().focused($focused, equals: .media) }
                }.padding().background(.quaternary, in: RoundedRectangle(cornerRadius: 18))
            }
            HStack(spacing: 8) {
                tile(visible ? "Hide" : "Show", visible ? "eye.slash" : "eye", .toggle)
                tile("Focus", "scope", .focus)
                tile("Edit Dock", "square.and.pencil", .edit)
            }
            HStack(spacing: 8) {
                tile("Auto-hide", "rectangle.bottomthird.inset.filled", .automatic, active: automatic)
                    .frame(width: 184).accessibilityValue(automatic ? "On" : "Off")
                tile("Settings", "gearshape", .settings)
            }
            HStack {
                Text("CoveDock").font(.headline)
                Spacer()
                Button("More…") { perform(.more) }.focusable().focused($focused, equals: .more)
            }.padding(.horizontal, 6)
        }.frame(width: 280).padding(14)
        .onAppear { focused = .toggle }
        .onKeyPress(keys: [.tab, .leftArrow, .rightArrow, .upArrow, .downArrow]) { key in
            let reverse = key.modifiers.contains(.shift) || key.key == .leftArrow || key.key == .upArrow
            let index = focused.flatMap { commands.firstIndex(of: $0) } ?? 0
            focused = commands[(index + (reverse ? -1 : 1) + commands.count) % commands.count]
            return .handled
        }
        .onKeyPress(.return) {
            guard let focused else { return .ignored }
            perform(focused)
            return .handled
        }
    }

    private func tile(_ title: String, _ symbol: String, _ command: Command, active: Bool = false) -> some View {
        Button { perform(command) } label: {
            VStack(spacing: 7) {
                Image(systemName: symbol).font(.title2)
                Text(title).font(.callout)
            }.frame(maxWidth: .infinity).frame(height: 84)
                .foregroundStyle(active ? Color.accentColor : .primary)
                .background(active ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.07),
                            in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain).accessibilityLabel(title)
            .focusable().focused($focused, equals: command)
    }
}
