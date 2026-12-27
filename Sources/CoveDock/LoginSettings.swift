import CoveCore
import ServiceManagement
import SwiftUI

@MainActor @Observable
final class ExtensionSettings {
    var layout = Layout()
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

    @State var appearance: Appearance
    let preview: (Appearance) -> Void

    var body: some View {
        Form {
            Section("Extensions") {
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
                    Text("No connected extensions")
                }
                ForEach(providers, id: \.self) { (id: String) in
                    let layout = extensions.layout
                    let status = layout.visibility(of: id)
                    HStack {
                        VStack(alignment: .leading) {
                            Text(id)
                            let position = layout.widgetIDs.firstIndex(of: id).map { " · Slot \($0 + 1)" } ?? ""
                            Text(status.rawValue + position).font(.caption)
                        }
                        Spacer()
                        if status != .disabled {
                            Button(status == .visible ? "Hide" : "Show") {
                                change(id, status == .visible ? .hidden : .visible)
                            }
                            .accessibilityLabel((status == .visible ? "Hide " : "Show ") + id)
                        }
                        Button(status == .disabled ? "Enable" : "Disable") {
                            change(id, status == .disabled ? .visible : .disabled)
                        }
                        .accessibilityLabel((status == .disabled ? "Enable " : "Disable ") + id)
                    }
                }
                Text("Hide removes a placement. Disable stops the provider and keeps its current slot. To uninstall an extension, remove its containing app in Finder.").font(.caption)
                if !manageClock && !providers.isEmpty { Text("Demo samples have no containing app.").font(.caption) }
            }
            Section("Appearance") {
                Picker("Widget size", selection: $appearance.size) {
                    Text("Standard").tag(WidgetSize.standard)
                    Text("Large").tag(WidgetSize.large)
                    Text("Extra Large").tag(WidgetSize.extraLarge)
                }
                Picker("Spacing", selection: $appearance.spacing) {
                    ForEach(WidgetSpacing.allCases, id: \.self) { option in
                        Text("\(option.rawValue) pt").tag(option)
                    }
                }
                Button("Reset Appearance") { appearance = Appearance() }
                    .disabled(appearance == Appearance())
            }
            .onChange(of: appearance) { _, value in preview(value) }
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
            }
            if let failure { Text(failure).foregroundStyle(.red) }
            Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
        }
        .formStyle(.grouped)
        .frame(width: 380, height: 570)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
    }
}
