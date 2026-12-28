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

    private static func deviceInfo() -> [String: Any] {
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

// MARK: - ViewModel

final class WebBridgeViewModel: ObservableObject {
    @Published private(set) var logs: [String] = []
    let handler = WebBridgeHandler()

    init() {
        handler.onEvent = { [weak self] line in
            let stamp = Date().formatted(date: .omitted, time: .standard)
            self?.logs.insert("[\(stamp)] \(line)", at: 0)
        }
    }
}

// MARK: - WKWebView 封装

private let webBridgeHTML = """
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
  :root { color-scheme: light dark; }
  body { font-family: -apple-system, system-ui, sans-serif; margin: 0; padding: 16px; background: transparent; }
  h2 { font-size: 16px; margin: 0 0 12px; }
  .buttons { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
  button { font-size: 14px; padding: 10px 8px; border-radius: 8px; border: none; background: #0a84ff; color: #fff; }
  button.secondary { background: #8e8e93; }
  #output { margin-top: 12px; padding: 10px; border-radius: 8px; background: rgba(142,142,147,0.15); font-family: ui-monospace, Menlo, monospace; font-size: 12px; white-space: pre-wrap; word-break: break-all; min-height: 60px; }
  .hint { font-size: 12px; opacity: 0.6; margin-top: 8px; }
</style>
</head>
<body>
<h2>WKScriptMessageHandlerWithReply</h2>
<div class="buttons">
  <button onclick="call('sum')">求和 1 + 2</button>
  <button onclick="call('deviceInfo')">获取设备信息</button>
  <button onclick="call('echo')">回显文本</button>
  <button onclick="call('delayed')">延迟 1 秒回复</button>
  <button class="secondary" onclick="call('fail')">触发错误</button>
</div>
<div id="output">点击按钮调用原生方法…</div>
<div class="hint">JS 侧：window.webkit.messageHandlers.bridge.postMessage(payload) 返回 Promise</div>
<script>
const payloads = {
  sum: { action: 'sum', a: 1, b: 2 },
  deviceInfo: { action: 'deviceInfo' },
  echo: { action: 'echo', text: 'Hello from JS' },
  delayed: { action: 'delayed' },
  fail: { action: 'fail' }
};
const output = document.getElementById('output');
function call(name) {
  const payload = payloads[name];
  output.textContent = '调用中…';
  window.webkit.messageHandlers.bridge.postMessage(payload)
    .then(reply => {
      output.textContent = JSON.stringify(reply, null, 2);
    })
    .catch(err => {
      output.textContent = 'Error: ' + (err && err.message ? err.message : String(err));
    });
}
</script>
</body>
</html>
"""

private func makeWebView(handler: WKScriptMessageHandlerWithReply) -> WKWebView {
    let configuration = WKWebViewConfiguration()
    configuration.userContentController.addScriptMessageHandler(handler, contentWorld: .page, name: bridgeName)
    let webView = WKWebView(frame: .zero, configuration: configuration)
    webView.loadHTMLString(webBridgeHTML, baseURL: nil)
    webView.isInspectable = true
    return webView
}

#if os(iOS)
struct WebBridgeRepresentable: UIViewRepresentable {
    let handler: WKScriptMessageHandlerWithReply

    func makeUIView(context: Context) -> WKWebView {
        makeWebView(handler: handler)
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: ()) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: bridgeName, contentWorld: .page)
    }
}
#elseif os(macOS)
struct WebBridgeRepresentable: NSViewRepresentable {
    let handler: WKScriptMessageHandlerWithReply

    func makeNSView(context: Context) -> WKWebView {
        makeWebView(handler: handler)
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    static func dismantleNSView(_ nsView: WKWebView, coordinator: ()) {
        nsView.configuration.userContentController.removeScriptMessageHandler(forName: bridgeName, contentWorld: .page)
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
                WebBridgeRepresentable(handler: viewModel.handler)
                    .frame(height: 320)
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
                        Text("页面通过 window.webkit.messageHandlers.bridge.postMessage 调用原生，原生通过 replyHandler 回复（Promise 形式）。")
                    }

                    Section {
                        Label("replyHandler 第一个参数为返回值（NSNumber / NSString / NSArray / NSDictionary / NSNull / NSDate），第二个参数为非 nil 错误信息时 Promise reject。", systemImage: "info.circle")
                        Label("handler 由 WKUserContentController 强引用，销毁时调用 removeScriptMessageHandler 解除。", systemImage: "link")
                    } header: {
                        Text("说明")
                    }
                }
            }
            .navigationTitle("JS 桥接")
        }
    }
}
