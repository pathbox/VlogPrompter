//
//  VlogPrompterApp.swift
//  VlogPrompter
//

import SwiftUI

@main
struct VlogPrompterApp: App {
    @StateObject private var store = ScriptStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
