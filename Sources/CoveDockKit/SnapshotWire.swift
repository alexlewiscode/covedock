import Foundation

@objc(CoveSnapshotWire)
package protocol SnapshotWire {
    func snapshot(reply: @escaping @Sendable (Data) -> Void)
}
