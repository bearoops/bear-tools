//
//  ContentView.swift
//  BearTools
//
//  Created by issuser on 2026/3/25.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            NetworkMonitorView()
                .tabItem {
                    Label("网络监控", systemImage: "wifi")
                }
            QRCodeScanView()
                .tabItem {
                    Label("扫码示例", systemImage: "qrcode.viewfinder")
                }
            WebBridgeView()
                .tabItem {
                    Label("JS 桥接", systemImage: "globe")
                }
            TransitionDemoView()
                .tabItem {
                    Label("转场动画", systemImage: "rectangle.on.rectangle")
                }
        }
    }
}
