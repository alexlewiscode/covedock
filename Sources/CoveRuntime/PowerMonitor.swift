import Foundation
import IOKit.ps

package struct BatteryReading: Equatable {
    package let percent: Int
    package let charging: Bool

    package init?(capacity: Int, maximum: Int, charging: Bool) {
        guard maximum > 0, (0...maximum).contains(capacity) else { return nil }
        percent = Int((Double(capacity) / Double(maximum) * 100).rounded())
        self.charging = charging
    }

    package static func label(_ reading: Self?) -> String {
        guard let reading else { return "No battery" }
        return "\(reading.percent)%" + (reading.charging ? " · Charging" : "")
    }

    package static func current() -> Self? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let item = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  item[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let capacity = item[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = item[kIOPSMaxCapacityKey] as? Int,
                  let charging = item[kIOPSIsChargingKey] as? Bool else { continue }
            return Self(capacity: capacity, maximum: maximum, charging: charging)
        }
        return nil
    }
}

@MainActor
package final class PowerMonitor {
    private var source: CFRunLoopSource?
    private let update: () -> Void

    package init(update: @escaping () -> Void) {
        self.update = update
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<PowerMonitor>.fromOpaque(context).takeUnretainedValue().update()
            }
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
    }

    isolated deinit {
        if let source { CFRunLoopSourceInvalidate(source) }
    }
}
