// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Structured additional-information section displayed below translations.
public struct AdditionalInfoRow: Identifiable, Hashable, Sendable {
    public let id: String
    public let category: String
    public let text: String

    public init(id: String, category: String, text: String) {
        self.id = id
        self.category = category
        self.text = text
    }
}

/// Builds structured dictionary / additional information rows from a `Translation` result,
/// porting upstream `AdditionalInfoComponent.kt` and `AdditionalInfo.kt`.
public enum AdditionalInfoBuilder {
    public static func buildRows(
        for translation: Translation,
        languageNameResolver: (String) -> String
    ) -> [AdditionalInfoRow] {
        var rows: [AdditionalInfoRow] = []

        if let detected = translation.detectedLanguage, !detected.isEmpty {
            rows.append(AdditionalInfoRow(
                id: "detected-\(detected)",
                category: "Detected language",
                text: languageNameResolver(detected)
            ))
        }

        if let transliterations = translation.transliterations {
            for (idx, item) in transliterations.enumerated() where !item.isEmpty {
                rows.append(AdditionalInfoRow(
                    id: "translit-\(idx)-\(item.hashValue)",
                    category: "Transliteration",
                    text: item
                ))
            }
        }

        if let definitions = translation.definitions {
            for (idx, def) in definitions.enumerated() {
                let text = AdditionalInfoBuilder.formatDefinition(def)
                guard !text.isEmpty else { continue }
                rows.append(AdditionalInfoRow(
                    id: "def-\(idx)-\(text.hashValue)",
                    category: "Definition",
                    text: text
                ))
            }
        }

        if let similar = translation.similar {
            for (idx, item) in similar.enumerated() where !item.isEmpty {
                rows.append(AdditionalInfoRow(
                    id: "similar-\(idx)-\(item.hashValue)",
                    category: "Similar",
                    text: item
                ))
            }
        }

        if let examples = translation.examples {
            for (idx, item) in examples.enumerated() where !item.isEmpty {
                rows.append(AdditionalInfoRow(
                    id: "example-\(idx)-\(item.hashValue)",
                    category: "Example",
                    text: item
                ))
            }
        }

        if let alternatives = translation.alternativeTranslations {
            for (idx, item) in alternatives.enumerated() where !item.isEmpty {
                rows.append(AdditionalInfoRow(
                    id: "alt-\(idx)-\(item.hashValue)",
                    category: "Alternative translations",
                    text: item
                ))
            }
        }

        return rows
    }

    public static func formatDefinition(_ definition: Definition) -> String {
        var parts: [String] = []
        if let type = definition.type, !type.isEmpty {
            parts.append(type)
        }
        if let text = definition.definition, !text.isEmpty {
            parts.append(text)
        }
        if let example = definition.example, !example.isEmpty {
            parts.append("Ex: \(example)")
        }
        if let synonym = definition.synonym, !synonym.isEmpty {
            parts.append("Syn: \(synonym)")
        }
        return parts.joined(separator: " • ")
    }

    /// Formats a translation and its definitions into a Markdown flashcard suitable for Anki/notes.
    public static func formatAnkiCardMarkdown(sourceText: String, translation: Translation) -> String {
        var lines: [String] = []
        lines.append("### \(sourceText)")
        lines.append("")
        lines.append(translation.translatedText)

        if let detected = translation.detectedLanguage, !detected.isEmpty {
            lines.append("")
            lines.append("*Detected: \(LanguageCatalog.englishName(for: detected))*")
        }
        if let defs = translation.definitions, !defs.isEmpty {
            lines.append("")
            lines.append("**Definitions:**")
            for def in defs {
                let text = formatDefinition(def)
                if !text.isEmpty {
                    lines.append("- \(text)")
                }
            }
        }
        if let similar = translation.similar, !similar.isEmpty {
            lines.append("")
            lines.append("**Synonyms / Similar:** \(similar.joined(separator: ", "))")
        }
        if let alts = translation.alternativeTranslations, !alts.isEmpty {
            lines.append("")
            lines.append("**Alternatives:** \(alts.joined(separator: ", "))")
        }
        return lines.joined(separator: "\n")
    }
}

/// Multi-format export service supporting semicolon Anki text, TSV, CSV, and JSON.
public enum PhrasebookExporter {
    public static func exportCSV(_ items: [HistoryItem]) -> String {
        var lines: [String] = ["source_lang,target_lang,source_text,translated_text"]
        for item in items {
            let cols = [
                item.sourceLanguageCode,
                item.targetLanguageCode,
                item.insertedText,
                item.translatedText
            ].map { escapeCSV($0) }
            lines.append(cols.joined(separator: ","))
        }
        return lines.joined(separator: "\n")
    }

    public static func exportTSV(_ items: [HistoryItem]) -> String {
        items.map { item in
            let cleanSource = item.insertedText.replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\n", with: "\\n")
            let cleanTranslated = item.translatedText.replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\n", with: "\\n")
            return "\(item.sourceLanguageCode)\t\(item.targetLanguageCode)\t\(cleanSource)\t\(cleanTranslated)"
        }.joined(separator: "\n")
    }

    public static func exportJSON(_ items: [HistoryItem]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(items)
    }

    public static func importJSON(_ data: Data, type: HistoryItemType = .history) throws -> [HistoryItem] {
        var items = try JSONDecoder().decode([HistoryItem].self, from: data)
        for idx in items.indices {
            items[idx].itemType = type
        }
        return items
    }

    private static func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return value
    }
}
