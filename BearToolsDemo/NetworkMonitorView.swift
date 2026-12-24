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

// MARK: - 展示辅助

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

    @Published private(set) var currentType: NWInterface.InterfaceType = .other
    @Published private(set) var changes: [ChangeRecord] = []
    @Published private(set) var isMonitoring = false

    private var monitor: NetworkMonitor?
    private var cancellables = Set<AnyCancellable>()

    init() {
        startMonitoring()
    }

    func startMonitoring() {
        stopMonitoring()
        let monitor = NetworkMonitor()
        self.monitor = monitor
        isMonitoring = true

        var isFirst = true
        monitor.networkType
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newType in
                guard let self else { return }
                if isFirst {
                    isFirst = false
                    self.currentType = newType
                    return
                }
                let oldType = self.currentType
                self.currentType = newType
                if oldType != newType {
                    self.changes.insert(
                        ChangeRecord(time: Date(), from: oldType, to: newType),
                        at: 0
                    )
                }
            }
            .store(in: &cancellables)
    }

    func stopMonitoring() {
        monitor?.stopMonitoring()
        monitor = nil
        cancellables.removeAll()
        isMonitoring = false
    }

    func restartMonitoring() {
        changes.removeAll()
        startMonitoring()
    }
}

// MARK: - View

struct NetworkMonitorView: View {
    @StateObject private var viewModel = NetworkMonitorViewModel()

    var body: some View {
        NavigationView {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: viewModel.currentType.symbolName)
                            .font(.system(size: 28))
                            .foregroundStyle(.tint)
                            .frame(width: 44, height: 44)
                            .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(viewModel.currentType.displayName)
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
                    Text("NetworkMonitor 基于 NWPathMonitor，监听网络路径变化并发布当前接口类型；重新开始会清空变化记录。")
                }

                Section {
                    if viewModel.changes.isEmpty {
                        Text("暂无变化，切换 Wi-Fi / 蜂窝 / 有线网络后会记录在这里。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(viewModel.changes) { record in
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
                    Text("变化记录（\(viewModel.changes.count)）")
                }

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
                    Text("示例代码位于 BearToolsDemo/NetworkMonitorView.swift，依赖 BearTools 的 NetworkMonitor。")
                }
            }
            .navigationTitle("网络监控")
        }
    }
}

