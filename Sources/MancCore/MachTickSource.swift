import Darwin

/// Protocol for reading CPU tick counts.
public protocol TickSource: Sendable {
    func read() -> [CPUTicks]
}

/// Mach-based CPU tick source that reads from host_processor_info.
public struct MachTickSource: TickSource {
    public init() {}
    
    public func read() -> [CPUTicks] {
        var processorCount: mach_msg_type_number_t = 0
        var processorInfo: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        
        let status = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &processorCount,
            &processorInfo,
            &infoCount
        )
        
        guard status == KERN_SUCCESS else { return [] }
        guard let info = processorInfo else { return [] }
        
        defer {
            vm_deallocate(
                mach_task_self_,
                vm_address_t(bitPattern: info),
                vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            )
        }
        
        var result: [CPUTicks] = []
        for i in 0..<Int(processorCount) {
            let offset = i * Int(CPU_STATE_MAX)
            let userVal = info[offset + Int(CPU_STATE_USER)]
            let systemVal = info[offset + Int(CPU_STATE_SYSTEM)]
            let idleVal = info[offset + Int(CPU_STATE_IDLE)]
            let niceVal = info[offset + Int(CPU_STATE_NICE)]
            
            result.append(CPUTicks(
                user: UInt32(userVal >= 0 ? userVal : 0),
                system: UInt32(systemVal >= 0 ? systemVal : 0),
                idle: UInt32(idleVal >= 0 ? idleVal : 0),
                nice: UInt32(niceVal >= 0 ? niceVal : 0)
            ))
        }
        
        return result
    }
}
