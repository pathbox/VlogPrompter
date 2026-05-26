//
//  Script.swift
//  VlogPrompter
//

import Foundation

struct Script: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var content: String
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var preview: String {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "（空稿）" }
        return String(trimmed.prefix(60))
    }
}
