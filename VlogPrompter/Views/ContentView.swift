//
//  ContentView.swift
//  VlogPrompter
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: ScriptStore
    @State private var showingNew = false

    var body: some View {
        NavigationStack {
            Group {
                if store.scripts.isEmpty {
                    ContentUnavailableView(
                        "还没有脚本",
                        systemImage: "doc.text",
                        description: Text("点击右上角加号，新建一份提词稿。")
                    )
                } else {
                    List {
                        ForEach(store.scripts) { script in
                            NavigationLink {
                                ScriptEditorView(script: script)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(script.title.isEmpty ? "未命名" : script.title)
                                        .font(.headline)
                                    Text(script.preview)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                    Text(script.updatedAt, style: .date)
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                        .onDelete { idx in store.delete(at: idx) }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Vlog 提词器")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingNew = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showingNew) {
                NavigationStack {
                    ScriptEditorView(script: Script(title: "", content: ""), isNew: true)
                }
            }
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView().environmentObject(ScriptStore())
    }
}
