import ServiceManagement
import SwiftUI

struct LoginSettings: View {
    @State private var status = SMAppService.mainApp.status
    @State private var failure: String?
    @State private var busy = false

    var body: some View {
        Form {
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
        .frame(width: 380, height: 210)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
    }
}
