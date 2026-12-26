import Foundation

struct Traffic: Equatable {
    let received, sent: UInt64

    // NET_RT_IFLIST2 supplies 64-bit counters even on high-throughput links.
    static func read(interface: String) -> Self? {
        let index = if_nametoindex(interface)
        guard index != 0 else { return nil }
        var mib = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, Int32(index)]
        var size = 0
        guard sysctl(&mib, 6, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var data = Data(count: size)
        return data.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) -> Self? in
            guard sysctl(&mib, 6, bytes.baseAddress, &size, nil, 0) == 0 else { return nil }
            var offset = 0
            while size - offset >= MemoryLayout<if_msghdr2>.size {
                let header = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                let length = Int(header.ifm_msglen)
                guard length >= 4, length <= size - offset else { return nil }
                if header.ifm_type == RTM_IFINFO2, header.ifm_index == index,
                   length >= MemoryLayout<if_msghdr2>.size, header.ifm_flags & IFF_UP != 0 {
                    return Self(received: header.ifm_data.ifi_ibytes, sent: header.ifm_data.ifi_obytes)
                }
                offset += length
            }
            return nil
        }
    }
}

struct Throughput {
    struct Rate: Equatable {
        let down, up: Double
    }

    private var last: (String, Traffic, ContinuousClock.Instant)?

    mutating func reset() { last = nil }

    mutating func sample(interface: String, read: (String) -> Traffic? = Traffic.read,
                         now: ContinuousClock.Instant = .now) -> Rate? {
        guard let value = read(interface) else { reset(); return nil }
        defer { last = (interface, value, now) }
        guard let (name, old, time) = last, name == interface,
              value.received >= old.received, value.sent >= old.sent else { return nil }
        let elapsed = time.duration(to: now)
        guard elapsed >= .milliseconds(500), elapsed <= .seconds(5) else { return nil }
        let parts = elapsed.components
        let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
        return Rate(down: Double(value.received - old.received) / seconds,
                    up: Double(value.sent - old.sent) / seconds)
    }
}
