//
//  ContentView.swift
//  BearTools
//
//  Created by issuser on 2026/3/25.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var fullPageModel = FullPageDemoModel()

    var body: some View {
        tabContent
            .environmentObject(fullPageModel)
    }

    private var tabContent: some View {
        ZStack {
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
                FilePickerDemoView()
                    .tabItem {
                        Label("文件选取", systemImage: "folder")
                    }
            }
            // macOS 整页转场：覆盖在 TabView 之上，连 Tab 栏一起被页面盖住
            #if os(macOS)
            if fullPageModel.isPresented {
                FullPageDetailView()
                    .transition(fullPageModel.transition.transition)
                    .zIndex(1)
            }
            #endif
        }
    }
}
