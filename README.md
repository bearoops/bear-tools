# BearTools

面向 Apple 平台的 Swift / Objective-C 基础工具库，包含命名空间式系统类型扩展、文件与日志写入、MIME 与媒体选择、二维码比特流解码、UI 组件以及运行时监控能力。

- 版本：`0.1.0`
- 最低支持：iOS 15.6，Swift 5.0
- 许可证：[Apache License 2.0](LICENSE)

## 集成

**Swift Package Manager**（推荐）：在 Xcode 中 `File → Add Package Dependencies`，添加 `https://github.com/bearoops/bear-tools.git`，选择 `BearTools` 产品；或在 `Package.swift` 中声明：

```swift
.package(url: "https://github.com/bearoops/bear-tools.git", from: "0.1.0")
```

**Xcode 工程**：打开 `BearTools.xcodeproj`，将 `BearTools` target 作为框架依赖添加到宿主工程；Objective-C 侧可 `#import <BearTools/BearTools.h>`，Swift 侧 `import BearTools`。

两种集成方式下 Swift 侧均为 `import BearTools`；SwiftPM 下 ObjC 部分作为独立的 `BearToolsObjC` 模块编译并随 `BearTools` 产品一同导出。

Swift 扩展统一挂在 `.bear` 命名空间下（遵循 `BearToolsCompatible`），避免直接给系统类添加裸方法造成命名冲突；少量不宜包装的扩展（如 `UISegmentedControl.selectedTitle`、`UITableView.dequeueOrCreateCell`）直接写在 `Extension.swift`。

## 模块一览

| 分类 | 文件 | 能力 |
|---|---|---|
| 命名空间扩展 | `BearToolsWrapper.swift`、`Extension.swift` | `UIApplication` / `UIWindowScene` / `UIView` / `FileManager` / `String` / `Data` / `URLComponents` / `HTTPCookie` / `HTTPURLResponse` / `DispatchQueue` 等 `.bear` 扩展，以及 `UISegmentedControl` / `UITableView` 直接扩展 |
| 基础工具 | `BTTools.swift`、`ObjcWrapper.swift`、`BTGlobalTools.h`、`ToolsConfig.swift`、`BTBaseModel.h/.m` | 环境配置与机型映射、日志宏、主线程派发、几何计算、颜色/Nib/方向控制、模型基类、语言枚举 |
| 文件与日志 | `MmapFile.swift` | 基于 `mmap` 的固定上限日志写入器，按页 `MS_ASYNC` 批量回写，上传前 `MS_SYNC` 落盘 |
| MIME 与媒体 | `MIME.swift`、`FilePicker.swift` | MIME 解析 / HTTP 头 / 扩展名与 `UTType` 互转、相册 / 相机 / 文件 App 的 async 选择入口 |
| 二维码解码 | `QRCodeParser.swift` | 从 `CIQRCodeDescriptor.errorCorrectedPayload` 按比特流还原内容，支持 Numeric / Alphanumeric / Byte / Kanji |
| UI 组件 | `BTAntiCaptureView.h/.m`、`BTHandwriteView.h/.m` | 敏感页面防截屏 / 防录屏、手写签名采集与图片导出（含无障碍播报） |
| 监控与诊断 | `MemoryMonitor.swift`、`RunLoopMonitor.swift`、`StackTraceHelper.swift` | 内存占用、主线程卡顿检测、主线程调用栈捕获 |

## 用法示例

### 命名空间扩展

```swift
import BearTools

UIApplication.shared.bear.keyWindow
DispatchQueue.main.bear.run {
    // 已在主线程执行
}
let mime = MIME.fromHttpHeader(contentType: "text/html; charset=utf-8")
```

### 环境配置

```swift
ToolsConfig.shared.setup(environment: .prod) // 只允许调用一次
let machine = ToolsConfig.shared.machine
```

### 文件日志（mmap）

```swift
let file = try MmapFile(filePath: path, maxSize: 1024 * 1024)
let written = try file.write(data: logData)   // 小于 logData.count 表示写满，需滚动新建文件
let content = file.readContent()
file.close(sync: true)                        // 上传前强制落盘；滚动/退出可用 sync: false
```

`MmapFile` 内部用 `NSLock` 保证线程安全，不依赖外部串行队列，也不监听 App 生命周期通知。

### 文件选择

```swift
let results = try await FilePicker.shared.pickFromAlbum(mime: [.jpeg, .png], limit: 1)
let image = try await results.first?.loadImage()
```

### 二维码内容还原

系统 `CIQRCodeDescriptor` 的 `errorCorrectedPayload` 已完成去交织，可直接按 ISO/IEC 18004 比特流解析；Byte 模式保留原始字节，便于按 GBK / GB18030 / UTF-8 重新解码：

```swift
var parser = try QRCodeParser(descriptor: descriptor)
let data = try parser.parseResult()
let text = String(data: data, encoding: .utf8)
    ?? String(data: data, encoding: String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
        CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
    )))
```

编码规则参考 [Thonky QR Code Tutorial · Data Encoding](https://www.thonky.com/qr-code-tutorial/data-encoding)。

### 主线程卡顿监控

```swift
RunLoopMonitor.shared.start { stackTrace, duration in
    print("主线程阻塞 \(duration)s\n\(stackTrace)")
}
// 需要时 RunLoopMonitor.shared.stop()
```

### 网络接口类型

`NWPath.bear.interfaceType` 可把当前路径映射为 Wi-Fi / 蜂窝 / 有线等接口类型，配合系统 `NWPathMonitor` 使用：

```swift
import Network
import BearTools

let monitor = NWPathMonitor()
monitor.pathUpdateHandler = { path in
    print("当前网络接口: \(path.bear.interfaceType)")
}
monitor.start(queue: .main)
// 需要时 monitor.cancel()
```

`BearToolsDemo` 包含五个示例页（iOS / macOS）：
- **网络监控**：使用 `NWPathMonitor` 与 `NWPath.bear.interfaceType` 展示当前网络接口类型、监控状态与变化记录，支持重新开始监控。
- **扫码示例**：生成测试二维码、从图片文件识别；iOS 额外支持相机实时扫码。识别结果经 `CIDetector` 拿到 `CIQRCodeDescriptor` 后交给 `QRCodeParser` 解析，Byte 模式依次尝试 UTF-8 / GB18030 解码。
- **JS 桥接**：对比两种 JS 调原生方案——`WKScriptMessageHandlerWithReply`（`postMessage` 直接返回 Promise）与 `WKScriptMessageHandler` + `callbackId`（原生用 `evaluateJavaScript` 调 `window.__legacyBridgeCallback` 回传结果），均演示成功 / 失败 / 异步回复。
- **转场动画**：用 `AnyTransition.modifier(active:identity:)` 实现缩放旋转、非对称弹入、3D 翻转、模糊淡入、遮罩展开等自定义转场，可切换弹簧 / 缓动 / 弹性曲线；用 `matchedGeometryEffect` 演示共享元素展开收起；整页转场在 iOS 上用 `UINavigationController` + `UIViewControllerAnimatedTransitioning` 自定义 push / pop 动画，并用 `UIPercentDrivenInteractiveTransition` + 左边缘手势支持交互式返回；macOS 上用根视图覆盖实现。
- **文件选取**：输入 MIME 字符串（支持精确类型、逗号分隔多类型、`image/*` 等通配符与 `*/*`），借助 `BearTools.MIME` 推导 `UTType` 筛选相册与系统文件，并对选中结果按 MIME 精确校验与展示；iOS 直接调用 `BearViews.FilePicker`，macOS 使用 `NSOpenPanel`。

## 测试

使用 Swift Testing，覆盖 `MIME`、`MmapFile`、`QRCodeParser`（43 个用例）。由于本库依赖 UIKit，只支持 iOS 模拟器运行测试，需在 Xcode 工程中执行：

```bash
xcodebuild test \
  -project BearTools.xcodeproj \
  -scheme BearToolsDemo \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:BearToolsTests
```

SwiftPM 侧可用 `swift build --triple arm64-apple-ios15.0-simulator --sdk $(xcrun --sdk iphonesimulator --show-sdk-path)` 验证编译（macOS 宿主上 `swift test` 无法直接执行 iOS 测试包）。

## 目录结构

```
bear-tools/
├── Package.swift            # SwiftPM 清单（BearToolsObjC + BearTools + BearToolsTests）
├── BearTools.xcodeproj      # 工程文件（含 BearTools / BearToolsDemo / BearToolsTests）
├── BearTools/               # 框架源码（Swift + ObjC + AppleDeviceMachines.json）
├── BearToolsDemo/           # SwiftUI 示例宿主 App
└── BearToolsTests/          # Swift Testing 单元测试
```
