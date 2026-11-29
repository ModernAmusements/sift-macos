import AppKit
import Darwin
import Foundation

enum MemoryService {
    static func snapshot() -> MemorySnapshot? {
        var statistics = vm_statistics64_data_t()
        var count = natural_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        var pageSize: vm_size_t = 0
        guard host_page_size(host, &pageSize) == KERN_SUCCESS else { return nil }
        let page = UInt64(pageSize)
        let used = (UInt64(statistics.active_count) + UInt64(statistics.wire_count) + UInt64(statistics.compressor_page_count)) * page
        let available = (UInt64(statistics.free_count) + UInt64(statistics.inactive_count)) * page
        return MemorySnapshot(usedBytes: used, availableBytes: available, totalBytes: ProcessInfo.processInfo.physicalMemory)
    }

    @MainActor
    static func runningApplications() -> [AppMemory] {
        NSWorkspace.shared.runningApplications.compactMap { application in
            guard let name = application.localizedName,
                  application.processIdentifier > 0,
                  let bytes = physicalFootprint(for: application.processIdentifier),
                  bytes > 0 else { return nil }
            return AppMemory(
                processIdentifier: application.processIdentifier,
                name: name,
                bundleIdentifier: application.bundleIdentifier,
                bytes: bytes
            )
        }.sorted { $0.bytes > $1.bytes }
    }

    private static func physicalFootprint(for pid: pid_t) -> UInt64? {
        var info = rusage_info_v2()
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V2, $0)
            }
        }
        guard status == 0 else { return nil }
        return info.ri_phys_footprint
    }
}
