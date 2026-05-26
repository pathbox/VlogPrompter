//
//  OCRService.swift
//  VlogPrompter
//

import Foundation
@preconcurrency import Vision
import UIKit

enum OCRService {

    /// 对单张/多张图片做识别，按段落拼接返回
    static func recognize(images: [UIImage]) async throws -> String {
        var pages: [String] = []
        for img in images {
            let text = try await recognize(image: img)
            if !text.isEmpty { pages.append(text) }
        }
        return pages.joined(separator: "\n\n")
    }

    static func recognize(image: UIImage) async throws -> String {
        guard let cg = image.cgImage else {
            throw NSError(domain: "OCR", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "图片无法读取"])
        }
        return try await withCheckedThrowingContinuation { cont in
            let request = VNRecognizeTextRequest { req, err in
                if let err = err {
                    cont.resume(throwing: err); return
                }
                let observations = (req.results as? [VNRecognizedTextObservation]) ?? []
                let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                cont.resume(returning: lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            // iOS 16+ 支持中文
            if #available(iOS 16.0, *) {
                request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
            } else {
                request.recognitionLanguages = ["en-US"]
            }

            let handler = VNImageRequestHandler(cgImage: cg, orientation: cgOrientation(image.imageOrientation), options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do { try handler.perform([request]) } catch { cont.resume(throwing: error) }
            }
        }
    }

    private static func cgOrientation(_ ui: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch ui {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
