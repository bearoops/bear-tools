//
//  NetworkMonitor.swift
//  BearTools
//
//  Created by issuser on 2026/3/25.
//

import Network
import CoreTelephony
import Combine

public class NetworkMonitor {

    private let pathMonitor = NWPathMonitor()
    public let networkType = CurrentValueSubject<NWInterface.InterfaceType, Never>(.other)

    public init() {
        startMonitoring()
    }
    
    deinit {
        stopMonitoring()
    }
    
    public func startMonitoring() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            self?.handlePathUpdate(path)
        }
        let queue = DispatchQueue(label: "com.bear.network.monitor")
        pathMonitor.start(queue: queue)
        handlePathUpdate(pathMonitor.currentPath)
    }
    
    public func stopMonitoring() {
        pathMonitor.cancel()
    }
    
    private func handlePathUpdate(_ path: NWPath) {
        let oldStatus = networkType.value
        let newStatus = determineNetworkStatus(from: path)
        networkType.send(newStatus)
        if oldStatus != newStatus {
            print("[NetworkMonitor] 网络状态变化: \(oldStatus) -> \(newStatus)")
        }
    }
    
    private func determineNetworkStatus(from path: NWPath) -> NWInterface.InterfaceType {
        switch path.status {
        case .satisfied:
            if path.usesInterfaceType(.wifi) {
                return .wifi
            } else if path.usesInterfaceType(.cellular) {
                return .cellular
            } else if path.usesInterfaceType(.wiredEthernet) {
                return .wiredEthernet
            } else {
                return .other
            }
        default:
            return .other
        }
    }
    
}
