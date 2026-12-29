// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import UIKit
import Vision

/// On-device OCR service using Apple Vision `VNRecognizeTextRequest`.
/// Ports upstream Tesseract image text extraction + annotated bounding box viewer.
public final class VisionOCRService: @unchecked Sendable {
    public init() {}

    /// Extracts recognized text components with normalized bounding boxes from a UIImage.
    public func recognizeText(in image: UIImage, preferredLanguageCode: String? = nil) async throws -> AnnotatedImageResult {
        guard let cgImage = image.cgImage else {
            throw TranslationEngineError.invalidConfiguration("Invalid image data.")
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                var components: [AnnotatedTextComponent] = []
                var lines: [String] = []

                for obs in observations {
                    guard let top = obs.topCandidates(1).first else { continue }
                    let box = obs.boundingBox
                    let component = AnnotatedTextComponent(
                        x: Double(box.origin.x),
                        y: Double(1.0 - box.origin.y - box.height),
                        width: Double(box.width),
                        height: Double(box.height),
                        text: top.string
                    )
                    components.append(component)
                    lines.append(top.string)
                }

                let fullText = lines.joined(separator: "\n")
                continuation.resume(returning: AnnotatedImageResult(components: components, fullText: fullText))
            }

            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            if let preferredLanguageCode, !preferredLanguageCode.isEmpty {
                let mapped = self.visionLanguageCode(for: preferredLanguageCode)
                if let supported = try? request.supportedRecognitionLanguages() {
                    if supported.contains(mapped) {
                        request.recognitionLanguages = [mapped]
                    } else if let fallback = supported.first(where: { $0.hasPrefix(mapped.prefix(2)) }) {
                        request.recognitionLanguages = [fallback]
                    }
                }
            }

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    public func visionLanguageCode(for isoCode: String) -> String {
        let norm = LanguageCatalog.normalize(isoCode)
        switch norm {
        case "zh": return "zh-Hans"
        case "zh-tw": return "zh-Hant"
        case "en": return "en-US"
        default: return norm.isEmpty ? "en-US" : norm
        }
    }
}
