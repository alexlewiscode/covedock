import ExtensionFoundation

extension AppExtensionPoint {
    @Definition
    static var widget: AppExtensionPoint {
        Name("widget")
        Scope(restriction: .none)
        UserInterface(false)
    }
}
