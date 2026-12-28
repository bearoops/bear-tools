//
//  WebBridgeView.swift
//  BearToolsDemo
//
//  Created by issuser on 2026/12/28.
//

import SwiftUI
import Combine
import WebKit
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

private let bridgeName = "bridge"
private let legacyBridgeName = "legacyBridge"

// MARK: - 原生消息处理

/// 实现 `WKScriptMessageHandlerWithReply`：接收 JS 的 postMessage，并通过 replyHandler 回复。
/// JS 侧 `window.webkit.messageHandlers.bridge.postMessage(payload)` 返回一个 Promise。
final class WebBridgeHandler: NSObject, WKScriptMessageHandlerWithReply {
    var onEvent: ((String) -> Void)?

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping (Any?, String?) -> Void
    ) {
        guard let body = message.body as? [String: Any],
              let action = body["action"] as? String else {
            onEvent?("收到非法消息：\(message.body)")
            replyHandler(nil, "消息格式错误：需要 { action: ... }")
            return
        }
        onEvent?("收到 action=\(action)")

        switch action {
        case "sum":
            let a = (body["a"] as? NSNumber)?.doubleValue ?? 0
            let b = (body["b"] as? NSNumber)?.doubleValue ?? 0
            let result = a + b
            onEvent?("回复 sum = \(result)")
            replyHandler(result, nil)

        case "deviceInfo":
            let info = Self.deviceInfo()
            onEvent?("回复 deviceInfo = \(info)")
            replyHandler(info, nil)

        case "echo":
            let text = body["text"] as? String ?? ""
            onEvent?("回复 echo = \(text)")
            replyHandler(text, nil)

        case "fail":
            onEvent?("回复错误：原生主动拒绝")
            replyHandler(nil, "原生拒绝了这次调用")

        case "delayed":
            onEvent?("收到 action=delayed，1 秒后异步回复")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                self?.onEvent?("异步回复 delayed")
                replyHandler("延迟 1 秒后的回复", nil)
            }

        default:
            onEvent?("未知 action：\(action)")
            replyHandler(nil, "未知 action：\(action)")
        }
    }

    static func deviceInfo() -> [String: Any] {
        let process = ProcessInfo.processInfo
        #if os(iOS)
        let platform = UIDevice.current.systemName
        let deviceName = UIDevice.current.name
        #elseif os(macOS)
        let platform = "macOS"
        let deviceName = Host.current().localizedName ?? "Mac"
        #else
        let platform = "Unknown"
        let deviceName = "Unknown"
        #endif
        return [
            "platform": platform,
            "systemVersion": process.operatingSystemVersionString,
            "deviceName": deviceName
        ]
    }
}

/// 传统 `WKScriptMessageHandler` 的 callbackId 方案：
/// postMessage 没有返回值，JS 生成 callbackId 并登记回调；原生处理完后用
/// `evaluateJavaScript` 调用 `window.__legacyBridgeCallback(callbackId, value, error)` 回调网页。
final class LegacyBridgeHandler: NSObject, WKScriptMessageHandler {
    weak var webView: WKWebView?
    var onEvent: ((String) -> Void)?

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let action = body["action"] as? String,
              let callbackId = body["callbackId"] as? String else {
            onEvent?("收到非法消息：\(message.body)")
            return
        }
        onEvent?("收到 action=\(action) callbackId=\(callbackId)")

        switch action {
        case "sum":
            let a = (body["a"] as? NSNumber)?.doubleValue ?? 0
            let b = (body["b"] as? NSNumber)?.doubleValue ?? 0
            let result = a + b
            onEvent?("回调 sum = \(result)（callbackId=\(callbackId)）")
            reply(callbackId: callbackId, value: result, error: nil)

        case "deviceInfo":
            let info = WebBridgeHandler.deviceInfo()
            onEvent?("回调 deviceInfo（callbackId=\(callbackId)）")
            reply(callbackId: callbackId, value: info, error: nil)

        case "echo":
            let text = body["text"] as? String ?? ""
            onEvent?("回调 echo = \(text)（callbackId=\(callbackId)）")
            reply(callbackId: callbackId, value: text, error: nil)

        case "fail":
            onEvent?("回调错误：原生主动拒绝（callbackId=\(callbackId)）")
            reply(callbackId: callbackId, value: nil, error: "原生拒绝了这次调用（callbackId）")

        case "delayed":
            onEvent?("收到 action=delayed，1 秒后 evaluateJavaScript 回调")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                guard let self else { return }
                self.onEvent?("异步回调 delayed（callbackId=\(callbackId)）")
                self.reply(callbackId: callbackId, value: "延迟 1 秒后的回复（callbackId）", error: nil)
            }

        default:
            onEvent?("未知 action：\(action)")
            reply(callbackId: callbackId, value: nil, error: "未知 action：\(action)")
        }
    }

    /// 用 evaluateJavaScript 把结果回传给网页，由网页侧的 __legacyBridgeCallback 触发 resolve / reject
    private func reply(callbackId: String, value: Any?, error: String?) {
        guard let webView else { return }
        let script = "window.__legacyBridgeCallback(\(Self.jsonLiteral(callbackId)), \(Self.jsonLiteral(value)), \(Self.jsonLiteral(error)))"
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    private static func jsonLiteral(_ value: Any?) -> String {
        guard let value else { return "null" }
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed]),
              let text = String(data: data, encoding: .utf8) else {
            return "null"
        }
        return text
    }
}

// MARK: - ViewModel

final class WebBridgeViewModel: ObservableObject {
    @Published private(set) var logs: [String] = []
    let replyHandler = WebBridgeHandler()
    let legacyHandler = LegacyBridgeHandler()

    init() {
        replyHandler.onEvent = { [weak self] line in
            self?.append("[WithReply] \(line)")
        }
        legacyHandler.onEvent = { [weak self] line in
            self?.append("[callbackId] \(line)")
        }
    }

    private func append(_ line: String) {
        let stamp = Date().formatted(date: .omitted, time: .standard)
        logs.insert("[\(stamp)] \(line)", at: 0)
    }
}

// MARK: - WKWebView 封装

private func makeWebView(
    replyHandler: WKScriptMessageHandlerWithReply,
    legacyHandler: LegacyBridgeHandler
) -> WKWebView {
    let configuration = WKWebViewConfiguration()
    configuration.userContentController.addScriptMessageHandler(replyHandler, contentWorld: .page, name: bridgeName)
    configuration.userContentController.add(legacyHandler, contentWorld: .page, name: legacyBridgeName)
    let webView = WKWebView(frame: .zero, configuration: configuration)
    legacyHandler.webView = webView
    loadBridgePage(into: webView)
    webView.isInspectable = true
    return webView
}

/// 从 App Bundle 加载 BridgeView.html（同步文件夹会自动把它作为资源打包）
private func loadBridgePage(into webView: WKWebView) {
    guard let url = Bundle.main.url(forResource: "BridgeView", withExtension: "html") else {
        webView.loadHTMLString("<html><body><p>缺少 BridgeView.html 资源</p></body></html>", baseURL: nil)
        return
    }
    webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
}

private func removeBridgeHandlers(from webView: WKWebView) {
    let controller = webView.configuration.userContentController
    controller.removeScriptMessageHandler(forName: bridgeName, contentWorld: .page)
    controller.removeScriptMessageHandler(forName: legacyBridgeName, contentWorld: .page)
}

#if os(iOS)
struct WebBridgeRepresentable: UIViewRepresentable {
    let replyHandler: WKScriptMessageHandlerWithReply
    let legacyHandler: LegacyBridgeHandler

    func makeUIView(context: Context) -> WKWebView {
        makeWebView(replyHandler: replyHandler, legacyHandler: legacyHandler)
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: ()) {
        removeBridgeHandlers(from: uiView)
    }
}
#elseif os(macOS)
struct WebBridgeRepresentable: NSViewRepresentable {
    let replyHandler: WKScriptMessageHandlerWithReply
    let legacyHandler: LegacyBridgeHandler

    func makeNSView(context: Context) -> WKWebView {
        makeWebView(replyHandler: replyHandler, legacyHandler: legacyHandler)
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    static func dismantleNSView(_ nsView: WKWebView, coordinator: ()) {
        removeBridgeHandlers(from: nsView)
    }
}
#endif

// MARK: - View

struct WebBridgeView: View {
    @StateObject private var viewModel = WebBridgeViewModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // macOS 上 WKWebView 放在 List 行内会撑开覆盖列表，这里单独置于顶部并固定高度
                WebBridgeRepresentable(
                    replyHandler: viewModel.replyHandler,
                    legacyHandler: viewModel.legacyHandler
                )
                .frame(height: 380)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.25), lineWidth: 0.5)
                )
                .padding(.horizontal, 16)
                .padding(.top, 12)

                List {
                    Section {
                        if viewModel.logs.isEmpty {
                            Text("暂无调用记录").font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(viewModel.logs, id: \.self) { line in
                                Text(line)
                                    .font(.system(.caption, design: .monospaced))
                                    .textSelection(.enabled)
                            }
                        }
                    } header: {
                        Text("原生收到的调用（\(viewModel.logs.count)）")
                    } footer: {
                        Text("上方两段示例分别使用 WKScriptMessageHandlerWithReply 与 WKScriptMessageHandler + callbackId，调用记录以前缀区分。")
                    }

                    Section {
                        Label("WithReply：postMessage 直接返回 Promise，原生通过 replyHandler 回复，iOS 14+ / macOS 11+ 可用。", systemImage: "info.circle")
                        Label("callbackId：postMessage 无返回值，JS 登记 callbackId 回调，原生 evaluateJavaScript 调 window.__legacyBridgeCallback 回传结果，兼容旧系统。", systemImage: "link")
                        Label("两者 handler 均由 WKUserContentController 强引用，销毁时调用 removeScriptMessageHandler 解除。", systemImage: "trash")
                    } header: {
                        Text("说明")
                    }
                }
            }
            .navigationTitle("JS 桥接")
        }
    }
}
