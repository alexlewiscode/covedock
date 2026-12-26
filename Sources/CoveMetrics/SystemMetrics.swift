import Darwin
import Foundation

struct Counters: Sendable {
    let user, system, idle, nice: UInt32
    let wiredBytes: UInt64

    func busy(since prior: Self) -> Double? {
        let work = UInt64(user &- prior.user) + UInt64(system &- prior.system) + UInt64(nice &- prior.nice)
        let total = work + UInt64(idle &- prior.idle)
        return total == 0 ? nil : 100 * Double(work) / Double(total)
    }

    static func read() -> Self? {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var cpu = host_cpu_load_info()
        var vm = vm_statistics64()
        let cpuCount = MemoryLayout.size(ofValue: cpu) / MemoryLayout<integer_t>.stride
        let vmCount = MemoryLayout.size(ofValue: vm) / MemoryLayout<integer_t>.stride
        var count = mach_msg_type_number_t(cpuCount)
        let cpuResult = withUnsafeMutablePointer(to: &cpu) {
            $0.withMemoryRebound(to: integer_t.self, capacity: cpuCount) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        count = mach_msg_type_number_t(vmCount)
        let vmResult = withUnsafeMutablePointer(to: &vm) {
            $0.withMemoryRebound(to: integer_t.self, capacity: vmCount) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard cpuResult == KERN_SUCCESS, vmResult == KERN_SUCCESS else { return nil }
        let ticks = cpu.cpu_ticks
        return Self(user: ticks.0, system: ticks.1, idle: ticks.2, nice: ticks.3,
                    wiredBytes: UInt64(vm.wire_count) * UInt64(getpagesize()))
    }
}

struct SystemMetrics: Sendable {
    let busyPercent: Double?
    let wiredGiB: Double
}

@MainActor
final class MetricSampler {
    private var task: Task<Void, Never>?
    private let read: () -> Counters?
    private let publish: (SystemMetrics?) -> Void
    private let interval: Duration

    init(interval: Duration = .seconds(2), read: @escaping () -> Counters? = Counters.read,
         publish: @escaping (SystemMetrics?) -> Void) {
        self.interval = interval
        self.read = read
        self.publish = publish
    }

    func setVisible(_ visible: Bool) {
        guard visible else { task?.cancel(); task = nil; return }
        guard task == nil else { return }
        task = Task { [read, publish, interval] in
            var previous: Counters?
            while !Task.isCancelled {
                let current = read()
                publish(current.map { sample in
                    SystemMetrics(busyPercent: previous.flatMap { sample.busy(since: $0) },
                                  wiredGiB: Double(sample.wiredBytes) / 1_073_741_824)
                })
                previous = current
                do { try await Task.sleep(for: interval) } catch { return }
            }
        }
    }

    isolated deinit { task?.cancel() }
}
