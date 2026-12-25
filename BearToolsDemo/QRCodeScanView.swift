//
//  QRCodeScanView.swift
//  BearToolsDemo
//
//  Created by issuser on 2026/12/25.
//

import SwiftUI
import Combine
import CoreImage
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import BearTools
#if os(iOS)
import AVFoundation
import UIKit
#endif

struct QRDecodeResult {
    let source: String
    let text: String
    let byteCount: Int
    let hex: String
    let version: Int
}

final class QRCodeScanViewModel: ObservableObject {
    @Published var message = "https://github.com/bearoops/bear-tools"
    @Published var generatedImage: CGImage?
    @Published var result: QRDecodeResult?
    @Published var errorMessage: String?

    private let detector: CIDetector? = CIDetector(
        ofType: CIDetectorTypeQRCode,
        context: nil,
        options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]
    )

    func generateAndScan() {
        errorMessage = nil
        result = nil
        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            errorMessage = "请输入二维码内容"
            return
        }
        guard let image = Self.generateQRImage(message: text) else {
            errorMessage = "生成二维码失败"
            return
        }
        generatedImage = image
        scan(image: image, source: "生成示例")
    }

    func scanFile(url: URL) {
        errorMessage = nil
        result = nil
        let didStart = url.startAccessingSecurityScopedResource()
        defer { if didStart { url.stopAccessingSecurityScopedResource() } }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            errorMessage = "无法读取图片：\(url.lastPathComponent)"
            return
        }
        scan(image: image, source: url.lastPathComponent)
    }

    func scan(image: CGImage, source: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let features = self.detector?.features(in: CIImage(cgImage: image)) ?? []
            let descriptors = features.compactMap { ($0 as? CIQRCodeFeature)?.symbolDescriptor }
            guard let descriptor = descriptors.first else {
                DispatchQueue.main.async {
                    self.errorMessage = "未在图片中识别到二维码"
                }
                return
            }
            self.scan(descriptor: descriptor, source: source)
        }
    }

    func scan(descriptor: CIQRCodeDescriptor, source: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                var parser = try QRCodeParser(descriptor: descriptor)
                let data = try parser.parseResult()
                let hex = data.prefix(128).map { String(format: "%02X", $0) }.joined(separator: " ")
                let result = QRDecodeResult(
                    source: source,
                    text: Self.decodeText(data),
                    byteCount: data.count,
                    hex: hex,
                    version: descriptor.symbolVersion
                )
                DispatchQueue.main.async {
                    self?.result = result
                    self?.errorMessage = nil
                }
            } catch {
                DispatchQueue.main.async {
                    self?.errorMessage = "解析失败：\(error)"
                }
            }
        }
    }

    private static func generateQRImage(message: String) -> CGImage? {
        guard let data = message.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)) else {
            return nil
        }
        return CIContext().createCGImage(output, from: output.extent)
    }

    private static func decodeText(_ data: Data) -> String {
        if let text = String(data: data, encoding: .utf8) {
            return text
        }
        let gb18030 = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        ))
        if let text = String(data: data, encoding: gb18030) {
            return text
        }
        return data.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}

struct QRCodeScanView: View {
    @StateObject private var viewModel = QRCodeScanViewModel()
    @State private var showImporter = false
    @State private var showScanner = false

    var body: some View {
        NavigationView {
            List {
                generateSection
                sourceSection
                resultSection
                noteSection
            }
            .navigationTitle("扫码示例")
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.image]) { result in
                switch result {
                case .success(let url):
                    viewModel.scanFile(url: url)
                case .failure(let error):
                    viewModel.errorMessage = error.localizedDescription
                }
            }
            #if os(iOS)
            .sheet(isPresented: $showScanner) {
                QRScannerSheet { descriptor in
                    viewModel.scan(descriptor: descriptor, source: "相机扫码")
                    showScanner = false
                }
            }
            #endif
        }
    }

    private var generateSection: some View {
        Section {
            TextField("二维码内容", text: $viewModel.message)
                .textFieldStyle(.roundedBorder)
            Button {
                viewModel.generateAndScan()
            } label: {
                Label("生成示例二维码并识别", systemImage: "qrcode")
            }
            if let image = viewModel.generatedImage {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(maxWidth: 200, maxHeight: 200)
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
            }
        } header: {
            Text("生成测试二维码")
        } footer: {
            Text("用 CIQRCodeGenerator 生成二维码，再由 CIDetector 识别并交给 QRCodeParser 解析。")
        }
    }

    private var sourceSection: some View {
        Section {
            Button {
                showImporter = true
            } label: {
                Label("从图片文件识别", systemImage: "photo")
            }
            #if os(iOS)
            Button {
                showScanner = true
            } label: {
                Label("相机扫码", systemImage: "camera.viewfinder")
            }
            #endif
        } header: {
            Text("识别来源")
        } footer: {
            #if os(iOS)
            Text("选择相册 / 文件中的二维码图片，或使用相机实时扫描。")
            #else
            Text("选择二维码图片文件进行识别。")
            #endif
        }
    }

    private var resultSection: some View {
        Section {
            if let error = viewModel.errorMessage {
                Text(error).font(.footnote).foregroundStyle(.red)
            } else if let result = viewModel.result {
                VStack(alignment: .leading, spacing: 6) {
                    Text(result.text)
                        .font(.body)
                        .textSelection(.enabled)
                    Text("来源：\(result.source) · 版本：\(result.version) · \(result.byteCount) 字节")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(result.hex)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            } else {
                Text("尚未识别，点击上方按钮生成或选择二维码。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("识别结果")
        }
    }

    private var noteSection: some View {
        Section {
            Label("CIQRCodeFeature.symbolDescriptor 提供 CIQRCodeDescriptor，QRCodeParser 从 errorCorrectedPayload 按比特流还原内容。", systemImage: "info.circle")
            Label("Byte 模式原样输出字节，依次尝试 UTF-8 / GB18030 解码。", systemImage: "textformat")
        } header: {
            Text("说明")
        }
    }
}

#if os(iOS)
final class QRScannerController: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    @Published var permissionDenied = false
    @Published var unavailable = false
    var onDescriptor: ((CIQRCodeDescriptor) -> Void)?

    private let queue = DispatchQueue(label: "com.bear.qr.scanner")
    private let detector = CIDetector(
        ofType: CIDetectorTypeQRCode,
        context: nil,
        options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]
    )
    private var isConfigured = false
    private var hasReported = false

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndStart()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.configureAndStart()
                    } else {
                        self?.permissionDenied = true
                    }
                }
            }
        default:
            permissionDenied = true
        }
    }

    private func configureAndStart() {
        guard !isConfigured else {
            startSession()
            return
        }
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else {
            unavailable = true
            return
        }
        session.beginConfiguration()
        if session.canAddInput(input) {
            session.addInput(input)
        }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(output) {
            session.addOutput(output)
        }
        session.commitConfiguration()
        isConfigured = true
        startSession()
    }

    private func startSession() {
        queue.async { [weak self] in
            guard let self, !self.session.isRunning else { return }
            self.session.startRunning()
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard !hasReported, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let features = detector?.features(in: CIImage(cvPixelBuffer: pixelBuffer)) ?? []
        guard let descriptor = features.compactMap({ ($0 as? CIQRCodeFeature)?.symbolDescriptor }).first else {
            return
        }
        hasReported = true
        DispatchQueue.main.async { [weak self] in
            self?.onDescriptor?(descriptor)
        }
    }
}

struct QRCameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

struct QRScannerSheet: View {
    let onDetect: (CIQRCodeDescriptor) -> Void
    @SwiftUI.Environment(\.dismiss) private var dismiss
    @StateObject private var controller = QRScannerController()

    var body: some View {
        ZStack {
            if controller.unavailable {
                Text("当前设备没有可用相机").foregroundStyle(.secondary)
            } else if controller.permissionDenied {
                Text("未获得相机权限，请在系统设置中开启").foregroundStyle(.secondary)
            } else {
                QRCameraPreview(session: controller.session).ignoresSafeArea()
            }
            VStack {
                HStack {
                    Spacer()
                    Button("关闭") { dismiss() }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding()
                }
                Spacer()
                Text("将二维码放入取景框内")
                    .font(.footnote)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 24)
            }
        }
        .onAppear {
            controller.onDescriptor = { descriptor in
                onDetect(descriptor)
            }
            controller.start()
        }
        .onDisappear {
            controller.stop()
        }
    }
}
#endif
