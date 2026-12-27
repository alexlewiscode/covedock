import SwiftUI

@main
struct ClockApp: App {
    var body: some Scene {
        Window("CoveDock Clock", id: "clock") {
            Text("Open CoveDock Settings → Manage System Extensions and allow Clock. Then enable Clock in CoveDock.")
                .frame(width: 320).padding()
        }
    }
}
