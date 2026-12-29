// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import UIKit

/// Formatting and text utilities ported from upstream `ext/FormatHTML.kt`, `ext/Capitalize.kt`,
/// `ext/FormatBytes.kt`, `ext/ExpOrNull.kt`, and `ShareActivity.kt` intent parsing.
public enum TextFormatting {
    /// Capitalizes the first character of a string matching upstream `String.capitalize()`.
    public static func capitalizeFirst(_ value: String) -> String {
        guard let first = value.first else { return value }
        return first.isLowercase ? first.uppercased() + value.dropFirst() : value
    }

    /// Formats a byte count to human-readable string matching upstream `formatBytes()`.
    public static func formatBytes(_ bytes: Int64) -> String {
        let kb = 1024.0
        let mb = kb * 1024.0
        let gb = mb * 1024.0
        if Double(bytes) >= gb {
            return String(format: "%.2f GB", Double(bytes) / gb)
        } else if Double(bytes) >= mb {
            return String(format: "%.2f MB", Double(bytes) / mb)
        } else if Double(bytes) >= kb {
            return String(format: "%.2f KB", Double(bytes) / kb)
        }
        return "\(bytes) B"
    }

    /// Strips HTML tags and decodes common HTML entities from scraped engine definitions/examples.
    /// Ports upstream `ext/FormatHTML.kt` and `ext/ToAnnotatedString.kt`.
    public static func cleanHTML(_ html: String) -> String {
        var result = html
        let entityMap: [(String, String)] = [
            ("&amp;", "&"),
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&#39;", "'"),
            ("&apos;", "'"),
            ("&nbsp;", " "),
            ("<br/>", "\n"),
            ("<br />", "\n"),
            ("<br>", "\n")
        ]
        for (entity, replacement) in entityMap {
            result = result.replacingOccurrences(of: entity, with: replacement, options: .caseInsensitive)
        }
        result = result.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Splits text into paragraphs suitable for display in dictionary breakdown views.
    public static func paragraphs(from text: String) -> [String] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// Reverses typical Android intent URI formats used by upstream `ShareActivity` / `TranslateTileService`:
    /// - `translate://translate?text=hello&source=en&target=de`
    /// - Plain shared text `"hello"`
    public static func parseSharedInput(url: URL?, sharedText: String? = nil) -> (text: String, source: String?, target: String?)? {
        if let url {
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let items = components?.queryItems ?? []
            func param(_ names: String...) -> String? {
                for name in names {
                    if let found = items.first(where: { $0.name.lowercased() == name.lowercased() })?.value,
                       !found.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return found
                    }
                }
                return nil
            }
            if let text = param("text", "q", "query") {
                let source = param("source", "from", "from_lang")
                let target = param("target", "to", "to_lang")
                return (text, source, target)
            }
        }
        if let sharedText, !sharedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return (sharedText, nil, nil)
        }
        return nil
    }
}

/// Clipboard utility matching upstream `ext/Clipboard.kt` and `TranslationComponent.kt` paste/forget behavior.
public enum ClipboardHelper {
    public static func copy(_ text: String) {
        UIPasteboard.general.string = text
    }

    public static func paste() -> String? {
        guard let value = UIPasteboard.general.string, !value.isEmpty else { return nil }
        return value
    }

    public static func clear() {
        UIPasteboard.general.string = ""
    }
}
