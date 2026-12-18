import Darwin
import Foundation
import IOKit.ps

public struct SystemSnapshot: Sendable {
    public var cpuUsage: Double = 0          // 0...1
    public var memoryUsed: Int64 = 0
    public var memoryTotal: Int64 = 0
    public var diskFree: Int64 = 0
    public var diskTotal: Int64 = 0
    public var batteryLevel: Double?         // 0...1, nil on desktops
    public var isCharging = false
    public init() {}
    public var memoryPressure: Double { memoryTotal > 0 ? Double(memoryUsed) / Double(memoryTotal) : 0 }
    public var diskUsedFraction: Double { diskTotal > 0 ? 1 - Double(diskFree) / Double(diskTotal) : 0 }
}

public struct ProcessUsage: Identifiable, Sendable {
    public var id: Int32 { pid }
    public let pid: Int32
    public let name: String
    public let cpu: Double     // percent of one core
    public let memory: Int64   // resident bytes
}

/// Samples CPU, memory, disk and battery. CPU usage is measured between consecutive samples.
public final class SystemMonitor: @unchecked Sendable {
    private var previousTicks: (used: UInt64, total: UInt64)?
    public init() {}

    public func sample() -> SystemSnapshot {
        var s = SystemSnapshot()
        s.cpuUsage = cpu()
        (s.memoryUsed, s.memoryTotal) = memory()
        (s.diskFree, s.diskTotal) = disk()
        (s.batteryLevel, s.isCharging) = battery()
        return s
    }

    private func cpu() -> Double {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard r == KERN_SUCCESS else { return 0 }
        let user = UInt64(info.cpu_ticks.0), sys = UInt64(info.cpu_ticks.1),
            idle = UInt64(info.cpu_ticks.2), nice = UInt64(info.cpu_ticks.3)
        let used = user + sys + nice, total = used + idle
        defer { previousTicks = (used, total) }
        guard let prev = previousTicks, total > prev.total else { return total > 0 ? Double(used) / Double(total) : 0 }
        return Double(used - prev.used) / Double(total - prev.total)
    }

    private func memory() -> (Int64, Int64) {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let r = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        let total = Int64(ProcessInfo.processInfo.physicalMemory)
        guard r == KERN_SUCCESS else { return (0, total) }
        let page = Int64(getpagesize())
        let used = (Int64(stats.active_count) + Int64(stats.wire_count) + Int64(stats.compressor_page_count)) * page
        return (min(used, total), total)
    }

    private func disk() -> (Int64, Int64) {
        let v = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey])
        return (v?.volumeAvailableCapacityForImportantUsage ?? 0, Int64(v?.volumeTotalCapacity ?? 0))
    }

    private func battery() -> (Double?, Bool) {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return (nil, false) }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any],
                  let cur = d[kIOPSCurrentCapacityKey] as? Int, let max = d[kIOPSMaxCapacityKey] as? Int, max > 0
            else { continue }
            return (Double(cur) / Double(max), (d[kIOPSIsChargingKey] as? Bool) ?? false)
        }
        return (nil, false)
    }

    /// The heaviest processes for the current user, by CPU then memory.
    public static func topProcesses(limit: Int = 6) -> [ProcessUsage] {
        let out = Shell.run("/bin/ps", ["-x", "-o", "pid=,pcpu=,rss=,comm="]).text
        let rows: [ProcessUsage] = out.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
            guard parts.count == 4, let pid = Int32(parts[0]), let cpu = Double(parts[1]), let rss = Int64(parts[2])
            else { return nil }
            let name = (String(parts[3]) as NSString).lastPathComponent
            return ProcessUsage(pid: pid, name: name, cpu: cpu, memory: rss * 1024)
        }
        return Array(rows.sorted { ($0.cpu, $0.memory) > ($1.cpu, $1.memory) }.prefix(limit))
    }
}
