import CoveCore
import ServiceManagement
import SwiftUI

struct LoginSettings: View {
    @State private var status = SMAppService.mainApp.status
    @State private var failure: String?
    @State private var busy = false

    @State var appearance: Appearance
    let preview: (Appearance) -> Void

    var body: some View {
        Form {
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
        .frame(width: 380, height: 390)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
    }
}
