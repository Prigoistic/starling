import AppKit
import Observation
import StarlingCore

@MainActor
@Observable
final class SystemMonitor {
    private(set) var cpu = 0.0
    private(set) var memory = 0.0
    private(set) var busiest: [ProcessLoad] = []

    @ObservationIgnored private var lastTicks: CPUTicks?
    @ObservationIgnored private var lastProcesses: [Int32: ProcessSample] = [:]
    @ObservationIgnored private var lastSampleAt: UInt64 = 0

    func run() async {
        while !Task.isCancelled {
            sample()
            try? await Task.sleep(for: .seconds(2))
        }
    }

    private func sample() {
        let now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        let ticks = Self.readTicks()
        let processes = Self.readProcesses()
        if let lastTicks, let ticks { cpu = ticks.usage(since: lastTicks) }
        if lastSampleAt > 0 {
            busiest = busiestProcesses(previous: lastProcesses, current: processes, elapsedNanos: now - lastSampleAt, limit: 3).map { load in
                var load = load
                if let app = NSRunningApplication(processIdentifier: load.pid)?.localizedName { load.name = app }
                return load
            }
        }
        memory = Self.readMemory()
        lastTicks = ticks
        lastProcesses = processes
        lastSampleAt = now
    }

    private static func readTicks() -> CPUTicks? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let t = info.cpu_ticks
        let user = UInt64(t.0), system = UInt64(t.1), idle = UInt64(t.2), nice = UInt64(t.3)
        return CPUTicks(busy: user + system + nice, total: user + system + idle + nice)
    }

    private static func readMemory() -> Double {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let pages = UInt64(info.active_count) + UInt64(info.wire_count) + UInt64(info.compressor_page_count)
        return min(1, Double(pages * UInt64(vm_kernel_page_size)) / Double(ProcessInfo.processInfo.physicalMemory))
    }

    private static let timebase: (numer: UInt64, denom: UInt64) = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return (UInt64(info.numer), UInt64(info.denom))
    }()

    private static func readProcesses() -> [Int32: ProcessSample] {
        let capacity = Int(proc_listallpids(nil, 0)) + 64
        var pids = [Int32](repeating: 0, count: capacity)
        let n = Int(proc_listallpids(&pids, Int32(capacity * MemoryLayout<Int32>.size)))
        var samples: [Int32: ProcessSample] = [:]
        var name = [CChar](repeating: 0, count: 256)
        for pid in pids.prefix(max(0, n)) where pid > 0 {
            var usage = rusage_info_v2()
            let ok = withUnsafeMutablePointer(to: &usage) {
                $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V2, $0) }
            }
            guard ok == 0, proc_name(pid, &name, UInt32(name.count)) > 0 else { continue }
            let ticks = usage.ri_user_time + usage.ri_system_time
            samples[pid] = ProcessSample(name: String(cString: name), cpuNanos: ticks * timebase.numer / timebase.denom)
        }
        return samples
    }
}
