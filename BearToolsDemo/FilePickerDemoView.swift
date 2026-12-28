//
//  FilePickerDemoView.swift
//  BearToolsDemo
//
//  Created by issuser on 2026/12/28.
//

import SwiftUI
import Combine
import UniformTypeIdentifiers
import BearTools
#if os(iOS)
import UIKit
import BearViews
#elseif os(macOS)
import AppKit
#endif

// MARK: - 选中结果

struct PickedFile: Identifiable {
    let id = UUID()
    let name: String
    let mime: MIME
    let size: Int?
    let previewData: Data?
    let source: String
    let accepted: Bool
}

private struct ThumbnailView: View {
    let data: Data
    var body: some View {
        Group {
            #if os(iOS)
            if let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: "photo")
            }
            #elseif os(macOS)
            if let image = NSImage(data: data) {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: "photo")
            }
            #endif
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .background(Color.secondary.opacity(0.12))
    }
}

// MARK: - MIME 筛选工具

/// 根据 URL 扩展名推断 MIME，并用允许的 MIME 列表（含通配符）校验
private func makePickedFile(url: URL, source: String, allowed: [MIME], size: Int? = nil) -> PickedFile {
    let ext = url.pathExtension.lowercased()
    let mime = UTType(filenameExtension: ext).flatMap { MIME(utType: $0) }
        ?? MIME.extToMimeMap[ext]
        ?? .octetStream
    let accepted = allowed.contains { mime.conforms(to: $0) }
    var preview: Data?
    if mime.isImage, let data = try? Data(contentsOf: url), data.count < 10_000_000 {
        preview = data
    }
    return PickedFile(name: url.lastPathComponent, mime: mime, size: size,
                      previewData: preview, source: source, accepted: accepted)
}

private func formatBytes(_ bytes: Int?) -> String {
    guard let bytes else { return "大小未知" }
    return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
}

// MARK: - ViewModel

final class FilePickerViewModel: ObservableObject {
    @Published var mimeText = "image/*"
    @Published private(set) var files: [PickedFile] = []
    @Published var errorMessage: String?

    /// 逗号或换行分隔，支持 "image/jpeg, image/png" 或 "image/*" 等写法
    var parsedMIMEs: [MIME] {
        mimeText.components(separatedBy: CharacterSet(charactersIn: ",\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .compactMap { MIME($0) }
    }

    var invalidEntries: [String] {
        mimeText.components(separatedBy: CharacterSet(charactersIn: ",\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && MIME($0) == nil }
    }

    var allowedUTTypes: [UTType] {
        parsedMIMEs.compactMap { $0.utType }
    }

    let presets = ["image/*", "image/jpeg,image/png", "application/pdf", "video/*", "audio/*", "text/*", "*/*"]

    func add(_ newFiles: [PickedFile]) {
        guard !newFiles.isEmpty else { return }
        files.insert(contentsOf: newFiles, at: 0)
        let rejected = newFiles.filter { !$0.accepted }.count
        errorMessage = rejected > 0 ? "有 \(rejected) 个文件不符合当前 MIME 筛选条件，仍列在下方供对比" : nil
    }

    func clear() {
        files = []
        errorMessage = nil
    }
}

// MARK: - View

struct FilePickerDemoView: View {
    @StateObject private var viewModel = FilePickerViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    mimeFilterSection
                    pickerButtonsSection
                    resultSection
                }
                .padding(16)
            }
            .navigationTitle("文件选取")
        }
    }

    // MARK: MIME 筛选输入

    private var mimeFilterSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("MIME 筛选").font(.headline)
            TextField("如 image/jpeg, image/png 或 image/*", text: $viewModel.mimeText)
                .textFieldStyle(.roundedBorder)
                .font(.system(.subheadline, design: .monospaced))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(viewModel.presets, id: \.self) { preset in
                        Button(preset) { viewModel.mimeText = preset }
                            .font(.caption)
                            .buttonStyle(.bordered)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("解析结果：\(viewModel.parsedMIMEs.map(\.stringValue).joined(separator: ", "))")
                    .font(.caption)
                Text("对应 UTType：\(viewModel.allowedUTTypes.map(\.identifier).joined(separator: ", "))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !viewModel.invalidEntries.isEmpty {
                    Text("无法解析：\(viewModel.invalidEntries.joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            .textSelection(.enabled)
        }
    }

    // MARK: 选取入口

    private var pickerButtonsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("选取来源").font(.headline)
            HStack(spacing: 10) {
                Button {
                    #if os(iOS)
                    pickAlbumOnIOS()
                    #else
                    openPanel(title: "选取图片", directory: picturesDirectory) { urls in
                        viewModel.add(urls.map { makePickedFile(url: $0, source: "相册/图片目录", allowed: viewModel.parsedMIMEs) })
                    }
                    #endif
                } label: {
                    Label("选取相册", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    #if os(iOS)
                    pickFilesOnIOS()
                    #else
                    openPanel(title: "选取系统文件", directory: nil) { urls in
                        viewModel.add(urls.map { makePickedFile(url: $0, source: "系统文件", allowed: viewModel.parsedMIMEs) })
                    }
                    #endif
                } label: {
                    Label("选取系统文件", systemImage: "folder")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            #if os(iOS)
            Text("iOS 直接调用 BearViews.FilePicker；传入由 MIME 字符串推导的 [MIME]，选中后再按 MIME 精确校验。")
                .font(.caption)
                .foregroundStyle(.secondary)
            #else
            Text("macOS 没有 PHPicker，相册入口打开系统「图片」目录的文件选择器，并按 MIME 过滤。")
                .font(.caption)
                .foregroundStyle(.secondary)
            #endif
            if let error = viewModel.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    // MARK: 结果列表

    private var resultSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("已选取（\(viewModel.files.count)）").font(.headline)
                Spacer()
                if !viewModel.files.isEmpty {
                    Button("清空") { viewModel.clear() }
                        .font(.caption)
                }
            }

            if viewModel.files.isEmpty {
                Text("尚未选取文件").font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.files) { file in
                    HStack(spacing: 10) {
                        if let data = file.previewData {
                            ThumbnailView(data: data)
                        } else {
                            Image(systemName: "doc")
                                .font(.title2)
                                .frame(width: 44, height: 44)
                                .foregroundStyle(.secondary)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(file.name).font(.subheadline).lineLimit(1)
                            HStack(spacing: 6) {
                                Text(file.mime.contentType)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(file.source)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Text(formatBytes(file.size))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: file.accepted ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(file.accepted ? .green : .orange)
                    }
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.secondary.opacity(0.08))
                    )
                }
            }
        }
    }

    // MARK: iOS：直接使用 BearViews.FilePicker

    #if os(iOS)
    private func pickAlbumOnIOS() {
        Task {
            do {
                let results = try await FilePicker.shared.pickFromAlbum(
                    mime: viewModel.parsedMIMEs,
                    limit: 10
                )
                var items: [PickedFile] = []
                for result in results {
                    let accepted = viewModel.parsedMIMEs.contains {
                        result.mime.conforms(to: $0)
                    }
                    var preview: Data?
                    var size = result.loadAssetSize()
                    if result.mime.isImage, let image = try? await result.loadImage(),
                       let data = image.jpegData(compressionQuality: 0.8) {
                        preview = data
                        size = size ?? data.count
                    }
                    items.append(PickedFile(
                        name: result.name.isEmpty ? "相册项目" : result.name,
                        mime: result.mime, size: size, previewData: preview,
                        source: "相册", accepted: accepted
                    ))
                }
                viewModel.add(items)
            } catch FilePicker.Err.cancel {
                // 用户取消选择
            } catch {
                viewModel.errorMessage = "相册选取失败：\(error.localizedDescription)"
            }
        }
    }

    private func pickFilesOnIOS() {
        Task {
            do {
                let results = try await FilePicker.shared.pickFromFileApp(
                    mime: viewModel.parsedMIMEs,
                    multiselect: true
                )
                // FilePicker 已把选中的文件复制到临时目录，loadAssetSize() 现在也支持直接读取该大小
                let items = results.compactMap { result -> PickedFile? in
                    guard let url = result.url else { return nil }
                    var preview: Data?
                    if result.mime.isImage, let data = try? Data(contentsOf: url),
                        data.count < 10_000_000 {
                        preview = data
                    }
                    let accepted = viewModel.parsedMIMEs.contains {
                        result.mime.conforms(to: $0)
                    }
                    return PickedFile(
                        name: url.lastPathComponent, mime: result.mime,
                        size: result.loadAssetSize(), previewData: preview,
                        source: "系统文件", accepted: accepted
                    )
                }
                viewModel.add(items)
            } catch FilePicker.Err.cancel {
                // 用户取消选择
            } catch {
                viewModel.errorMessage = "文件选取失败：\(error.localizedDescription)"
            }
        }
    }
    #endif

    // MARK: macOS 文件面板

    #if os(macOS)
    private var picturesDirectory: URL? {
        FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
    }

    private func openPanel(title: String, directory: URL?, completion: @escaping ([URL]) -> Void) {
        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = viewModel.allowedUTTypes
        if let directory { panel.directoryURL = directory }
        panel.begin { response in
            guard response == .OK else { return }
            let urls = panel.urls
            DispatchQueue.main.async { completion(urls) }
        }
    }
    #endif
}
