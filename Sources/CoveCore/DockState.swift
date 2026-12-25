package struct DockState: Equatable, Sendable {
    package let enabledIDs: [String]

    package init(enabledIDs: [String]) {
        self.enabledIDs = enabledIDs
    }
}
