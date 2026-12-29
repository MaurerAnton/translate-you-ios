// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import Combine
import Vision

/// Represents an on-device OCR language pack entry.
/// Ports upstream `obj/TessLanguage.kt` and `obj/TessLanguageResponse.kt` onto Apple Vision.
public struct OCRLanguagePack: Identifiable, Hashable, Codable, Sendable {
    public var id: String { code }
    public let code: String
    public let name: String
    public let displayLabel: String
    public let approximateSizeBytes: Int64

    public init(code: String, name: String, displayLabel: String, approximateSizeBytes: Int64) {
        self.code = code
        self.name = name
        self.displayLabel = displayLabel
        self.approximateSizeBytes = approximateSizeBytes
    }
}

/// Manages on-device OCR languages and preferred image-translation language.
/// Ports upstream `TessModel.kt`, `TessHelper.kt`, `TessSettings.kt`.
@MainActor
public final class OCRViewModel: ObservableObject {
    public let preferences: PreferencesStore

    @Published public var searchQuery: String = ""
    @Published public var availableLanguages: [OCRLanguagePack] = []
    @Published public var selectedOCRSourceCode: String = ""
    @Published public var isRefreshing: Bool = false

    public init(preferences: PreferencesStore) {
        self.preferences = preferences
        self.selectedOCRSourceCode = preferences.string(for: PreferenceKey.sourceLanguage + "_ocr", defaultValue: "")
        self.availableLanguages = OCRViewModel.builtInVisionLanguages()
    }

    /// Full curated list of on-device Vision OCR languages with English names.
    public static func builtInVisionLanguages() -> [OCRLanguagePack] {
        let entries: [(String, String, String, Int64)] = [
            ("ar-SA", "Arabic", "ar", 4_200_000),
            ("zh-Hans", "Chinese (Simplified)", "zh-Hans", 5_600_000),
            ("zh-Hant", "Chinese (Traditional)", "zh-Hant", 5_400_000),
            ("en-US", "English", "en", 3_100_000),
            ("fr-FR", "French", "fr", 3_400_000),
            ("de-DE", "German", "de", 3_500_000),
            ("it-IT", "Italian", "it", 3_200_000),
            ("pt-BR", "Portuguese", "pt", 3_300_000),
            ("es-ES", "Spanish", "es", 3_400_000),
            ("ru-RU", "Russian", "ru", 4_800_000),
            ("ja-JP", "Japanese", "ja", 6_100_000),
            ("ko-KR", "Korean", "ko", 5_200_000),
            ("uk-UA", "Ukrainian", "uk", 4_600_000),
            ("th-TH", "Thai", "th", 4_900_000),
            ("vi-VT", "Vietnamese", "vi", 4_100_000),
            ("tr-TR", "Turkish", "tr", 3_800_000),
            ("pl-PL", "Polish", "pl", 3_600_000),
            ("nl-NL", "Dutch", "nl", 3_400_000),
            ("sv-SE", "Swedish", "sv", 3_300_000),
            ("da-DK", "Danish", "da", 3_200_000),
            ("nb-NO", "Norwegian", "nb", 3_300_000),
            ("fi-FI", "Finnish", "fi", 3_500_000),
            ("cs-CZ", "Czech", "cs", 3_500_000),
            ("hu-HU", "Hungarian", "hu", 3_600_000),
            ("ro-RO", "Romanian", "ro", 3_500_000),
            ("el-GR", "Greek", "el", 3_900_000),
            ("he-IL", "Hebrew", "he", 4_000_000),
            ("hi-IN", "Hindi", "hi", 4_700_000),
            ("id-ID", "Indonesian", "id", 3_600_000),
            ("ms-MY", "Malay", "ms", 3_600_000),
            ("bg-BG", "Bulgarian", "bg", 4_000_000),
            ("hr-HR", "Croatian", "hr", 3_700_000),
            ("sk-SK", "Slovak", "sk", 3_500_000),
            ("ca-ES", "Catalan", "ca", 3_400_000)
        ]
        return entries.map { entry in
            OCRLanguagePack(
                code: entry.0,
                name: entry.1,
                displayLabel: entry.2,
                approximateSizeBytes: entry.3
            )
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public var filteredLanguages: [OCRLanguagePack] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return availableLanguages }
        return availableLanguages.filter {
            $0.name.lowercased().contains(q) || $0.code.lowercased().contains(q)
        }
    }

    /// Returns true if the language is supported by Vision on the current runtime OS.
    public func isAvailableOnDevice(_ code: String) -> Bool {
        let mapped = VisionOCRService().visionLanguageCode(for: code)
        guard let supported = try? VNRecognizeTextRequest().supportedRecognitionLanguages() else {
            return true
        }
        return supported.contains(mapped) || supported.contains(where: { $0.hasPrefix(mapped.prefix(2)) })
    }

    public func selectPreferredSource(_ code: String) {
        selectedOCRSourceCode = code
        preferences.setString(code, for: PreferenceKey.sourceLanguage + "_ocr")
    }

    public func visionLanguageCode() -> String? {
        selectedOCRSourceCode.isEmpty ? nil : VisionOCRService().visionLanguageCode(for: selectedOCRSourceCode)
    }
}
