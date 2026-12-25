//
//  NetworkMonitorView.swift
//  BearToolsDemo
//
//  Created by issuser on 2026/12/24.
//

import SwiftUI
import Combine
import Network
import BearTools

extension NWInterface.InterfaceType {
    var displayName: String {
        switch self {
        case .wifi: return "Wi-Fi"
        case .cellular: return "蜂窝网络"
        case .wiredEthernet: return "有线网络"
        case .loopback: return "回环"
        case .other: return "其他 / 未连接"
        @unknown default: return "未知"
        }
    }

    var symbolName: String {
        switch self {
        case .wifi: return "wifi"
        case .cellular: return "antenna.radiowaves.left.and.right"
        case .wiredEthernet: return "network"
        case .loopback: return "arrow.triangle.2.circlepath"
        case .other: return "questionmark.circle"
        @unknown default: return "questionmark.circle"
        }
    }
}

// MARK: - ViewModel

final class NetworkMonitorViewModel: ObservableObject {
    struct ChangeRecord: Identifiable {
        let id = UUID()
        let time: Date
        let from: NWInterface.InterfaceType
        let to: NWInterface.InterfaceType
    }

    @Published private(set) var networkType: NWInterface.InterfaceType = .other
    @Published private(set) var records: [ChangeRecord] = []
    @Published private(set) var isMonitoring = false

    private var monitor: NWPathMonitor?
    private var hasReceivedInitialPath = false

    func handleUpdate(path: NWPath) {
        let newType = path.bear.interfaceType
        guard hasReceivedInitialPath else {
            // 首次回调只同步当前状态，不算一次「变化」
            hasReceivedInitialPath = true
            networkType = newType
            return
        }
        let oldType = networkType
        if oldType != newType {
            networkType = newType
            records.insert(
                ChangeRecord(time: Date(), from: oldType, to: newType),
                at: 0
            )
        }
    }
    
    func stopMonitoring() {
        // NWPathMonitor cancel 后不可复用，必须丢弃并在下次启动时重建
        monitor?.cancel()
        monitor = nil
        hasReceivedInitialPath = false
        isMonitoring = false
    }

    func startMonitoring() {
        stopMonitoring()
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            self?.handleUpdate(path: path)
        }
        monitor.start(queue: .main)
        self.monitor = monitor
        isMonitoring = true
    }

    func restartMonitoring() {
        records.removeAll()
        startMonitoring()
    }
}

// MARK: - View

struct NetworkMonitorView: View {
    @StateObject private var viewModel = NetworkMonitorViewModel()

    var body: some View {
        NavigationView {
            List {
                statusSection
                logSection
                infoSection
            }
            .navigationTitle("网络监控")
            .onAppear {
                viewModel.startMonitoring()
            }
            .onDisappear {
                viewModel.stopMonitoring()
            }
        }
    }
    
    var statusSection: some View {
        Section {
            HStack(spacing: 14) {
                Image(systemName: viewModel.networkType.symbolName)
                    .font(.system(size: 28))
                    .foregroundStyle(.tint)
                    .frame(width: 44, height: 44)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.networkType.displayName)
                        .font(.title3.weight(.semibold))
                    HStack(spacing: 6) {
                        Circle()
                            .fill(viewModel.isMonitoring ? Color.green : Color.secondary)
                            .frame(width: 8, height: 8)
                        Text(viewModel.isMonitoring ? "监控中" : "已停止")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .padding(.vertical, 6)

            Button {
                viewModel.restartMonitoring()
            } label: {
                Label("重新开始监控", systemImage: "arrow.clockwise")
            }
            .font(.callout)
        } header: {
            Text("当前网络接口")
        } footer: {
            Text("基于 NWPathMonitor 监听网络路径变化；重新开始会清空变化记录。")
        }
    }
    
    var logSection: some View {
        Section {
            if viewModel.records.isEmpty {
                Text("暂无变化，切换 Wi-Fi / 蜂窝 / 有线网络后会记录在这里。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.records) { record in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: record.from.symbolName)
                                .foregroundStyle(.secondary)
                            Text(record.from.displayName)
                                .foregroundStyle(.secondary)
                            Image(systemName: "arrow.right")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                            Image(systemName: record.to.symbolName)
                                .foregroundStyle(.tint)
                            Text(record.to.displayName)
                                .fontWeight(.medium)
                        }
                        .font(.callout)
                        Text(record.time.formatted(date: .omitted, time: .standard))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
        } header: {
            Text("变化记录（\(viewModel.records.count)）")
        }
    }
    
    var infoSection: some View {
        Section {
            #if os(iOS)
            Label("iPhone / iPad 常见 Wi-Fi、蜂窝网络；iPad 或扩展坞可能为有线网络。", systemImage: "iphone")
            #elseif os(macOS)
            Label("Mac 常见 Wi-Fi 与有线网络；不会出现蜂窝网络。", systemImage: "desktopcomputer")
            #else
            Label("网络接口类型以当前平台实际支持为准。", systemImage: "network")
            #endif
            Label("无可用网络路径时，接口类型会回到「其他 / 未连接」。", systemImage: "exclamationmark.triangle")
        } header: {
            Text("平台说明")
        } footer: {
            Text("示例代码位于 BearToolsDemo/NetworkMonitorView.swift，接口类型判断依赖 BearTools 的 NWPath.bear.interfaceType。")
        }
    }
}

