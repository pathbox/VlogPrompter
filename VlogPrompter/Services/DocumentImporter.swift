//
//  DocumentImporter.swift
//  VlogPrompter
//
//  支持解析 TXT / MD / RTF / RTFD / DOCX。
//  DOCX 内置 ZIP 解析 + Compression 解压 + 极简 XML 文本抽取，iOS 原生无第三方依赖。
//  旧版 .doc（二进制 OLE）iOS 无能为力，提示用户另存为 .docx。
//

import Foundation
import Compression
import UIKit

enum DocumentImporter {

    static func extractText(from url: URL) throws -> String {
        let needsScope = url.startAccessingSecurityScopedResource()
        defer { if needsScope { url.stopAccessingSecurityScopedResource() } }

        let ext = url.pathExtension.lowercased()
        let data = try Data(contentsOf: url)

        switch ext {
        case "txt", "md", "markdown", "log", "csv":
            return decodeText(data: data)
        case "rtf":
            if let attr = try? NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.rtf],
                documentAttributes: nil) {
                return attr.string
            }
            return decodeText(data: data)
        case "rtfd":
            if let attr = try? NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.rtfd],
                documentAttributes: nil) {
                return attr.string
            }
            return decodeText(data: data)
        case "docx":
            return try parseDocx(data: data)
        case "doc":
            // 试一次：有的 .doc 实际是改了扩展名的 docx
            if let docxText = try? parseDocx(data: data),
               !docxText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return docxText
            }
            throw ImportError.unsupportedDoc
        default:
            // 兜底当文本读
            return decodeText(data: data)
        }
    }

    // MARK: - Text decoding

    private static func decodeText(data: Data) -> String {
        if let s = String(data: data, encoding: .utf8) { return s }
        if let s = String(data: data, encoding: .utf16) { return s }
        let gbk = String.Encoding(rawValue:
            CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        if let s = String(data: data, encoding: gbk) { return s }
        return String(data: data, encoding: .ascii) ?? ""
    }

    // MARK: - DOCX

    private static func parseDocx(data: Data) throws -> String {
        guard let documentXML = try MiniZip.extractFile(named: "word/document.xml", from: data) else {
            throw ImportError.parseFailed
        }
        let xml = String(data: documentXML, encoding: .utf8) ?? ""
        return extractDocxText(from: xml)
    }

    /// 从 docx 的 document.xml 抽取段落文本：
    /// - <w:t>…</w:t>：文字
    /// - <w:tab/>：制表
    /// - <w:br/>：换行
    /// - <w:p>：段落分隔
    private static func extractDocxText(from xml: String) -> String {
        var output = ""

        let paragraphPattern = #"<w:p\b[^>]*>([\s\S]*?)</w:p>"#
        let textPattern = #"<w:t(?:\s[^>]*)?>([\s\S]*?)</w:t>|<w:tab/>|<w:br/>"#

        guard let pRegex = try? NSRegularExpression(pattern: paragraphPattern, options: []),
              let tRegex = try? NSRegularExpression(pattern: textPattern, options: []) else {
            // 降级：移除所有标签
            return xml.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">")
                .replacingOccurrences(of: "&quot;", with: "\"")
                .replacingOccurrences(of: "&apos;", with: "'")
        }

        let nsXml = xml as NSString
        let pMatches = pRegex.matches(in: xml, options: [], range: NSRange(location: 0, length: nsXml.length))

        if pMatches.isEmpty {
            // 没匹到段落，整段抽 <w:t>
            let all = tRegex.matches(in: xml, options: [], range: NSRange(location: 0, length: nsXml.length))
            for m in all { output += extractRunText(m, in: nsXml) }
            return decodeXMLEntities(output)
        }

        for pm in pMatches {
            let pBody = nsXml.substring(with: pm.range(at: 1))
            let pNs = pBody as NSString
            let runs = tRegex.matches(in: pBody, options: [], range: NSRange(location: 0, length: pNs.length))
            var paragraph = ""
            for r in runs { paragraph += extractRunText(r, in: pNs) }
            output += paragraph + "\n"
        }
        // 段落间收紧到单空行
        let collapsed = output
            .replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return decodeXMLEntities(collapsed)
    }

    private static func extractRunText(_ m: NSTextCheckingResult, in source: NSString) -> String {
        let whole = source.substring(with: m.range)
        if whole.contains("<w:tab") { return "\t" }
        if whole.contains("<w:br")  { return "\n" }
        if m.numberOfRanges >= 2, m.range(at: 1).location != NSNotFound {
            return source.substring(with: m.range(at: 1))
        }
        return ""
    }

    private static func decodeXMLEntities(_ s: String) -> String {
        s.replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'")
    }

    enum ImportError: LocalizedError {
        case unsupportedDoc
        case parseFailed

        var errorDescription: String? {
            switch self {
            case .unsupportedDoc:
                return "iOS 不原生支持旧版 .doc 二进制格式。请用 Word/Pages 另存为 .docx 后再导入。"
            case .parseFailed:
                return "解析 DOCX 失败，请确认文件未损坏，或转成 TXT 后导入。"
            }
        }
    }
}

// MARK: - Minimal ZIP reader (read-only, supports stored & deflate)

enum MiniZip {

    /// 从 zip data 中按文件名取出对应条目内容。找不到返回 nil。
    static func extractFile(named name: String, from data: Data) throws -> Data? {
        guard let cd = findCentralDirectory(in: data) else { return nil }
        var p = cd.start
        for _ in 0..<cd.entryCount {
            // Central directory file header signature 0x02014b50
            guard p + 46 <= data.count,
                  read32(data, p) == 0x02014b50 else { return nil }
            let compressionMethod = read16(data, p + 10)
            let compressedSize = Int(read32(data, p + 20))
            let uncompressedSize = Int(read32(data, p + 24))
            let fileNameLen = Int(read16(data, p + 28))
            let extraLen   = Int(read16(data, p + 30))
            let commentLen = Int(read16(data, p + 32))
            let localHeaderOffset = Int(read32(data, p + 42))
            guard p + 46 + fileNameLen <= data.count else { return nil }
            let fileNameData = data.subdata(in: (p + 46)..<(p + 46 + fileNameLen))
            let fileName = String(data: fileNameData, encoding: .utf8) ?? ""

            if fileName == name {
                return try readLocalEntry(data: data,
                                          localHeaderOffset: localHeaderOffset,
                                          compressionMethod: compressionMethod,
                                          compressedSize: compressedSize,
                                          uncompressedSize: uncompressedSize)
            }
            p += 46 + fileNameLen + extraLen + commentLen
        }
        return nil
    }

    private static func readLocalEntry(data: Data,
                                       localHeaderOffset: Int,
                                       compressionMethod: UInt16,
                                       compressedSize: Int,
                                       uncompressedSize: Int) throws -> Data {
        // Local file header signature 0x04034b50
        guard localHeaderOffset + 30 <= data.count,
              read32(data, localHeaderOffset) == 0x04034b50 else {
            throw NSError(domain: "MiniZip", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Invalid local header"])
        }
        let nameLen = Int(read16(data, localHeaderOffset + 26))
        let extraLen = Int(read16(data, localHeaderOffset + 28))
        let dataStart = localHeaderOffset + 30 + nameLen + extraLen
        guard dataStart + compressedSize <= data.count else {
            throw NSError(domain: "MiniZip", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "Compressed data out of bounds"])
        }
        let compressed = data.subdata(in: dataStart..<(dataStart + compressedSize))

        switch compressionMethod {
        case 0: // Stored
            return compressed
        case 8: // Deflate
            return try inflate(compressed, expectedSize: uncompressedSize)
        default:
            throw NSError(domain: "MiniZip", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "Unsupported compression method \(compressionMethod)"])
        }
    }

    private static func inflate(_ data: Data, expectedSize: Int) throws -> Data {
        let dstCapacity = max(expectedSize, data.count * 8, 1024)
        let dst = UnsafeMutablePointer<UInt8>.allocate(capacity: dstCapacity)
        defer { dst.deallocate() }

        let result = data.withUnsafeBytes { (src: UnsafeRawBufferPointer) -> Int in
            guard let base = src.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return 0 }
            return compression_decode_buffer(dst, dstCapacity, base, data.count, nil, COMPRESSION_ZLIB)
        }
        if result == 0 { // 可能是 buffer 不够大，再试一次扩容
            let big = max(dstCapacity * 4, 1024 * 1024)
            let big2 = UnsafeMutablePointer<UInt8>.allocate(capacity: big)
            defer { big2.deallocate() }
            let r2 = data.withUnsafeBytes { (src: UnsafeRawBufferPointer) -> Int in
                guard let base = src.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return 0 }
                return compression_decode_buffer(big2, big, base, data.count, nil, COMPRESSION_ZLIB)
            }
            guard r2 > 0 else {
                throw NSError(domain: "MiniZip", code: 4,
                              userInfo: [NSLocalizedDescriptionKey: "Inflate failed"])
            }
            return Data(bytes: big2, count: r2)
        }
        return Data(bytes: dst, count: result)
    }

    // MARK: - Central directory

    private struct CDInfo { let start: Int; let entryCount: Int }

    private static func findCentralDirectory(in data: Data) -> CDInfo? {
        // EOCD signature 0x06054b50, max comment 0xFFFF, EOCD itself 22 bytes
        let len = data.count
        guard len >= 22 else { return nil }
        let maxBack = min(len, 22 + 0xFFFF)
        var i = len - 22
        let lower = len - maxBack
        while i >= lower {
            if read32(data, i) == 0x06054b50 {
                let entryCount = Int(read16(data, i + 10))
                let cdOffset = Int(read32(data, i + 16))
                return CDInfo(start: cdOffset, entryCount: entryCount)
            }
            i -= 1
        }
        return nil
    }

    private static func read16(_ data: Data, _ offset: Int) -> UInt16 {
        let b0 = UInt16(data[offset])
        let b1 = UInt16(data[offset + 1])
        return b0 | (b1 << 8)
    }

    private static func read32(_ data: Data, _ offset: Int) -> UInt32 {
        let b0 = UInt32(data[offset])
        let b1 = UInt32(data[offset + 1])
        let b2 = UInt32(data[offset + 2])
        let b3 = UInt32(data[offset + 3])
        return b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
    }
}
