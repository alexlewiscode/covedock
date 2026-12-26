import Foundation

@objc(CoveSnapshotWire)
package protocol SnapshotWire {
    func perform(_ action: String, reply: @escaping @Sendable (Bool) -> Void)
    func snapshot(reply: @escaping @Sendable (Data) -> Void)
}
