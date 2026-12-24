import Foundation
import QuartzCore

public class RunLoopMonitor: NSObject {
    
    public static let shared = RunLoopMonitor()
    
    public typealias BlockMonitorCallback = (_ stackTrace: String, _ duration: TimeInterval) -> Void
    
    private var observer: CFRunLoopObserver?
    private var lastActivityTime: TimeInterval = 0
    private var checkTimer: DispatchSourceTimer?
    private var running = false
    
    private let threshold: TimeInterval
    private let checkInterval: TimeInterval
    private var callback: BlockMonitorCallback?
    
    public init(threshold: TimeInterval = 1, checkInterval: TimeInterval = 0.1) {
        self.threshold = threshold
        self.checkInterval = checkInterval
        super.init()
    }
    
    public func start(callback: @escaping BlockMonitorCallback) {
        guard observer == nil else { return }
        self.callback = callback
        observer = CFRunLoopObserverCreateWithHandler(
            kCFAllocatorDefault,
            CFRunLoopActivity.allActivities.rawValue,
            true, 0
        ) { _, activity in
            switch activity {
            case .beforeWaiting, .exit:
                self.running = false
            case .entry, .beforeTimers, .beforeSources, .afterWaiting:
                self.running = true
                self.lastActivityTime = CACurrentMediaTime()
            default:
                break
            }
        }
        if let observer = observer {
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        }
        startCheckTimer()
    }
    
    public func stop() {
        if let observer = observer {
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
            self.observer = nil
        }
        checkTimer?.cancel()
        checkTimer = nil
    }
    
    private func startCheckTimer() {
        let queue = DispatchQueue(label: "com.example.runloop.monitor", qos: .background)
        checkTimer = DispatchSource.makeTimerSource(queue: queue)
        checkTimer?.schedule(deadline: .now(), repeating: checkInterval)
        checkTimer?.setEventHandler { [weak self] in
            guard let self = self, self.running else { return }
            let timeSinceLastActivity = CACurrentMediaTime() - self.lastActivityTime
//            print("startCheckTimer: \(timeSinceLastActivity)")
            if timeSinceLastActivity > self.threshold {
                let stackTrace = StackTraceHelper.captureMainThreadBacktrace()
                    .joined(separator: "\n")
                self.callback?(stackTrace, timeSinceLastActivity)
            }
        }
        checkTimer?.resume()
    }
}
