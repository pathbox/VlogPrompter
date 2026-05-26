//
//  ScriptStore.swift
//  VlogPrompter
//

import Foundation
import SwiftUI

@MainActor
final class ScriptStore: ObservableObject {
    @Published var scripts: [Script] = []

    private let fileURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return dir.appendingPathComponent("scripts.json")
    }()

    init() {
        load()
        if scripts.isEmpty {
            scripts = [
                Script(title: "示例脚本", content: "欢迎使用 Vlog 提词器。\n\n- 手动输入或导入 TXT、Word 文档\n- 拍照或选图自动 OCR\n- 用文档扫描仪一键扫书\n\n点击右上角播放按钮，开始你的录制。")
            ]
            save()
        }
    }

    func add(_ script: Script) {
        scripts.insert(script, at: 0)
        save()
    }

    func update(_ script: Script) {
        guard let idx = scripts.firstIndex(where: { $0.id == script.id }) else { return }
        var s = script
        s.updatedAt = Date()
        scripts[idx] = s
        save()
    }

    func delete(at offsets: IndexSet) {
        scripts.remove(atOffsets: offsets)
        save()
    }

    func delete(_ script: Script) {
        scripts.removeAll { $0.id == script.id }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        if let arr = try? JSONDecoder().decode([Script].self, from: data) {
            scripts = arr
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(scripts) {
            try? data.write(to: fileURL, options: [.atomic])
        }
    }
}
