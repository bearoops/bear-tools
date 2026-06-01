import Foundation
import Darwin

@_silgen_name("swift_demangle")
private func swift_demangle(
    _ mangledName: UnsafePointer<CChar>?,
    _ mangledNameLength: UInt,
    _ outputBuffer: UnsafeMutablePointer<CChar>?,
    _ outputBufferSize: UnsafeMutablePointer<UInt>?,
    _ flags: UInt32
) -> UnsafeMutablePointer<CChar>?

enum MainThreadInfo {
    static var thread: thread_t = 0
}

struct StackFrameEntry {
    let previous: UnsafePointer<StackFrameEntry>?
    let returnAddress: UInt
}

public class StackTraceHelper {
    
    public static func registerMainThread() {
        precondition(Thread.isMainThread)
        MainThreadInfo.thread = mach_thread_self()
    }

    static func threadState(of thread: thread_t) -> arm_thread_state64_t? {

        var state = arm_thread_state64_t()

        var count = mach_msg_type_number_t(
            MemoryLayout<arm_thread_state64_t>.size /
            MemoryLayout<natural_t>.size
        )

        let kr = withUnsafeMutablePointer(to: &state) {
            $0.withMemoryRebound(
                to: natural_t.self,
                capacity: Int(count)
            ) {
                thread_get_state(
                    thread,
                    thread_state_flavor_t(ARM_THREAD_STATE64),
                    $0,
                    &count
                )
            }
        }

        guard kr == KERN_SUCCESS else {
            return nil
        }

        return state
    }
    
    static func symbolName(for address: UInt) -> String {

        var info = Dl_info()

        let result = dladdr(
            UnsafeRawPointer(bitPattern: address),
            &info
        )

        guard result != 0 else {
            return String(format: "0x%lx", address)
        }

        let image = info.dli_fname.map {
            String(cString: $0)
        } ?? "?"

        var symbol = info.dli_sname.map {
            String(cString: $0)
        } ?? "?"
        symbol = demangle(symbol)

        return "\(symbol) (\(image))"
    }
    
    static func demangle(_ symbol: String) -> String {

        return symbol.withCString { cString in

            guard let demangledPtr = swift_demangle(
                cString,
                UInt(strlen(cString)),
                nil,
                nil,
                0
            ) else {
                return symbol
            }

            defer {
                free(demangledPtr)
            }

            return String(cString: demangledPtr)
        }
    }
    
    static func captureMainThreadBacktrace(
        maxDepth: Int = 50
    ) -> [String] {

        let mainThread = MainThreadInfo.thread

        guard mainThread != 0 else {
            return []
        }

        thread_suspend(mainThread)

        defer {
            thread_resume(mainThread)
        }

        guard let state = threadState(of: mainThread) else {
            return []
        }

        var results: [String] = []

        let pc = UInt(state.__pc)

        results.append(
            "0 \(symbolName(for: pc))"
        )

        var framePointer = UnsafePointer<StackFrameEntry>(
            bitPattern: UInt(state.__fp)
        )

        var index = 1

        while let frame = framePointer,
              index < maxDepth {

            let address = frame.pointee.returnAddress

            if address == 0 {
                break
            }

            results.append(
                "\(index) \(symbolName(for: address))"
            )

            framePointer = frame.pointee.previous

            index += 1
        }

        return results
    }
    
}
