import SwiftUI

@main
struct Provider: App {
    @State private var preview = "Loading…"

    var body: some Scene {
        Window("Snapshot Preview", id: "preview") {
            Text(preview).font(.title2).padding(32).task {
                do {
                    let bytes = try await Example.snapshot(id: "preview", now: Int64(Date().timeIntervalSince1970))
                    let item = try JSONDecoder().decode(Snapshot.self, from: bytes)
                    preview = "\(item.title) · \(item.value)"
                } catch { preview = "Snapshot unavailable" }
            }
        }
    }
}
