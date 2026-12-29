// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import NaturalLanguage

/// Offline language detection service powered by Apple NaturalLanguage (`NLLanguageRecognizer`).
/// Used as a client-side fallback when a translation engine does not support automatic language
/// detection (e.g., Glosbe, Apertium, Wikimedia MinT) and to enrich simultaneous results.
public struct DetectedLanguageCandidate: Hashable, Sendable {
    public let code: String
    public let englishName: String
    public let confidence: Double

    public init(code: String, englishName: String, confidence: Double) {
        self.code = code
        self.englishName = englishName
        self.confidence = confidence
    }
}

public enum LocalLanguageDetector {
    /// Detects the most likely source language ISO-639-1 code for input text.
    public static func detectLanguageCode(for text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return nil }

        // Fast script heuristics for scripts NLLanguageRecognizer may under-rank on short strings
        if let scriptGuess = scriptHeuristic(for: trimmed) {
            return scriptGuess
        }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(trimmed)
        if let dominant = recognizer.dominantLanguage?.rawValue {
            return recognizedToIsoCode(dominant)
        }
        return nil
    }

    /// Returns ranked language hypotheses with confidence scores in [0, 1].
    public static func rankedCandidates(for text: String, limit: Int = 5) -> [DetectedLanguageCandidate] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(trimmed)
        let hypotheses = recognizer.languageHypotheses(withMaximum: limit)
        return hypotheses
            .sorted { $0.value > $1.value }
            .prefix(limit)
            .map { pair in
                let iso = recognizedToIsoCode(pair.key.rawValue)
                return DetectedLanguageCandidate(
                    code: iso,
                    englishName: LanguageCatalog.englishName(for: iso),
                    confidence: Double(pair.value)
                )
            }
    }

    /// Normalizes Apple NLLanguage identifiers (which may include region or script subtags) to ISO-639-1.
    public static func recognizedToIsoCode(_ raw: String) -> String {
        let normalized = LanguageCatalog.normalize(raw)
        if !normalized.isEmpty {
            return normalized
        }
        return raw.lowercased()
    }

    /// Provides fast fallback resolution for clearly non-Latin Unicode scripts.
    public static func scriptHeuristic(for text: String) -> String? {
        var hiraganaKatakana = 0
        var hangul = 0
        var han = 0
        var arabic = 0
        var hebrew = 0
        var devanagari = 0
        var thai = 0
        var latin = 0

        for scalar in text.unicodeScalars {
            let v = scalar.value
            switch v {
            case 0x3040...0x30FF:
                hiraganaKatakana += 1
            case 0xAC00...0xD7AF, 0x1100...0x11FF:
                hangul += 1
            case 0x4E00...0x9FFF:
                han += 1
            case 0x0600...0x06FF, 0x0750...0x077F:
                arabic += 1
            case 0x0590...0x05FF:
                hebrew += 1
            case 0x0900...0x097F:
                devanagari += 1
            case 0x0E00...0x0E7F:
                thai += 1
            case 0x0041...0x005A, 0x0061...0x007A:
                latin += 1
            default:
                break
            }
        }

        // Japanese text almost always mixes Kana and Kanji
        if hiraganaKatakana >= 2 {
            return "ja"
        }
        if hangul >= 2 {
            return "ko"
        }
        if han >= 2 && latin == 0 && hiraganaKatakana == 0 {
            return "zh"
        }
        if arabic >= 3 && latin == 0 {
            return "ar"
        }
        if hebrew >= 3 && latin == 0 {
            return "he"
        }
        if devanagari >= 3 && latin == 0 {
            return "hi"
        }
        if thai >= 3 && latin == 0 {
            return "th"
        }
        return nil
    }

    /// Resolves a fallback source language for engines that cannot auto-detect from `nil`.
    public static func resolveSourceForStrictEngine(query: String, selectedSource: Language) -> Language? {
        if !selectedSource.code.isEmpty {
            return selectedSource
        }
        guard let detectedCode = detectLanguageCode(for: query) else {
            return nil
        }
        return Language(code: detectedCode, name: LanguageCatalog.englishName(for: detectedCode))
    }
}
