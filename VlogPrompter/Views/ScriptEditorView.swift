//
//  ScriptEditorView.swift
//  VlogPrompter
//

import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ScriptEditorView: View {
    @EnvironmentObject var store: ScriptStore
    @Environment(\.dismiss) private var dismiss

    @State var script: Script
    var isNew: Bool = false

    @State private var showFileImporter = false
    @State private var showPhotoPicker = false
    @State private var showCameraPicker = false
    @State private var showScanner = false
    @State private var showPlayer = false

    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isProcessing = false
    @State private var processingHint: String = ""
    @State private var alertMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            TextField("标题（如：开箱视频脚本）", text: $script.title)
                .font(.title3.weight(.semibold))
                .padding(.horizontal)
                .padding(.top, 12)

            Divider().padding(.top, 8)

            ZStack(alignment: .topLeading) {
                TextEditor(text: $script.content)
                    .font(.system(size: 17))
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .scrollContentBackground(.hidden)
                if script.content.isEmpty {
                    Text("在这里输入提词内容，或者使用下方工具栏导入文件 / 拍照 / 扫描…")
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 17)
                        .padding(.top, 16)
                        .allowsHitTesting(false)
                }
            }

            ImportToolbar(
                onImportFile: { showFileImporter = true },
                onPickPhoto: { showPhotoPicker = true },
                onCamera: { showCameraPicker = true },
                onScan: { showScanner = true }
            )
        }
        .overlay {
            if isProcessing {
                ZStack {
                    Color.black.opacity(0.35).ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView().tint(.white).scaleEffect(1.2)
                        Text(processingHint)
                            .foregroundStyle(.white)
                            .font(.subheadline)
                    }
                    .padding(24)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
        .navigationTitle(isNew ? "新建脚本" : "编辑脚本")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isNew {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    save()
                    showPlayer = true
                } label: {
                    Image(systemName: "play.circle.fill")
                        .font(.title3)
                }
                .disabled(script.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("保存") { save(); dismiss() }
                    .bold()
            }
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: allowedTypes(),
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result)
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhoto, matching: .images)
        .onChange(of: selectedPhoto) { _, newItem in
            if let newItem { handlePhotoItem(newItem) }
        }
        .fullScreenCover(isPresented: $showCameraPicker) {
            CameraPicker(
                onPicked: { img in handleImages([img]) },
                onCancel: {}
            )
            .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showScanner) {
            DocumentScannerView(
                onCompletion: { imgs in handleImages(imgs) },
                onCancel: {}
            )
            .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showPlayer) {
            TeleprompterView(text: script.content)
        }
        .alert("提示", isPresented: Binding(get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } })) {
            Button("好") { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "")
        }
    }

    // MARK: - Save

    private func save() {
        if isNew {
            store.add(script)
        } else {
            store.update(script)
        }
    }

    // MARK: - Imports

    private func allowedTypes() -> [UTType] {
        var types: [UTType] = [.plainText, .text, .utf8PlainText, .rtf]
        if let docx = UTType("org.openxmlformats.wordprocessingml.document") { types.append(docx) }
        if let doc = UTType("com.microsoft.word.doc") { types.append(doc) }
        types.append(.data) // 兜底
        return types
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            isProcessing = true
            processingHint = "正在解析文件…"
            Task {
                do {
                    let text = try DocumentImporter.extractText(from: url)
                    await MainActor.run {
                        appendText(text, defaultTitle: url.deletingPathExtension().lastPathComponent)
                        isProcessing = false
                    }
                } catch {
                    await MainActor.run {
                        isProcessing = false
                        alertMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                    }
                }
            }
        case .failure(let err):
            alertMessage = err.localizedDescription
        }
    }

    private func handlePhotoItem(_ item: PhotosPickerItem) {
        isProcessing = true
        processingHint = "图片识别中…"
        Task {
            do {
                if let data = try await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    let text = try await OCRService.recognize(image: img)
                    await MainActor.run {
                        appendText(text)
                        isProcessing = false
                        selectedPhoto = nil
                    }
                } else {
                    await MainActor.run {
                        isProcessing = false
                        alertMessage = "未能读取选中的图片"
                        selectedPhoto = nil
                    }
                }
            } catch {
                await MainActor.run {
                    isProcessing = false
                    alertMessage = error.localizedDescription
                    selectedPhoto = nil
                }
            }
        }
    }

    private func handleImages(_ images: [UIImage]) {
        guard !images.isEmpty else { return }
        isProcessing = true
        processingHint = images.count > 1 ? "扫描识别中（\(images.count) 页）…" : "图片识别中…"
        Task {
            do {
                let text = try await OCRService.recognize(images: images)
                await MainActor.run {
                    appendText(text)
                    isProcessing = false
                }
            } catch {
                await MainActor.run {
                    isProcessing = false
                    alertMessage = error.localizedDescription
                }
            }
        }
    }

    private func appendText(_ text: String, defaultTitle: String? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            alertMessage = "没有识别到文字"
            return
        }
        if script.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            script.content = trimmed
        } else {
            script.content += "\n\n" + trimmed
        }
        if script.title.trimmingCharacters(in: .whitespaces).isEmpty,
           let t = defaultTitle, !t.isEmpty {
            script.title = t
        }
    }
}

private struct ImportToolbar: View {
    var onImportFile: () -> Void
    var onPickPhoto: () -> Void
    var onCamera: () -> Void
    var onScan: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 0) {
                ToolbarButton(icon: "doc.badge.arrow.up", title: "文件") { onImportFile() }
                ToolbarButton(icon: "photo.on.rectangle", title: "图片") { onPickPhoto() }
                ToolbarButton(icon: "camera", title: "拍照") { onCamera() }
                ToolbarButton(icon: "doc.viewfinder", title: "扫描") { onScan() }
            }
            .padding(.vertical, 6)
            .background(.bar)
        }
    }
}

private struct ToolbarButton: View {
    let icon: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 19, weight: .medium))
                Text(title).font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color(.label).opacity(0.78))
    }
}
