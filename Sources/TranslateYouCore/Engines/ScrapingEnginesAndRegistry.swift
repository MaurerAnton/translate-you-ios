// SPDX-License-Identifier: GPL-3.0-only

import Foundation

// MARK: - 16. Bing Translator Engine (upstream BingEngine)

public final class BingEngine: TranslationEngine {
    public override var name: String { "Bing" }
    public override var defaultUrl: String { "https://www.bing.com/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .disabled }

    private static let userAgent = "Mozilla/5.0 (X11; Linux x86_64; rv:159.0) Gecko/20100101 Firefox/159.0"

    private struct BingDetectedLanguageDTO: Decodable {
        let language: String
    }

    private struct BingTranslationDTO: Decodable {
        let text: String
        let to: String
    }

    private struct BingResponseItemDTO: Decodable {
        let detectedLanguage: BingDetectedLanguageDTO
        let translations: [BingTranslationDTO]
        let usedLLM: Bool?
    }

    private func fetchTranslatorPage() async throws -> String {
        let url = try buildURL(path: "translator")
        return try await http.sendString(
            url: url,
            headers: ["User-Agent": Self.userAgent]
        )
    }

    public override func getLanguages() async throws -> [Language] {
        let page = try await fetchTranslatorPage()
        guard let codesRaw = RegexHelper.firstGroup(
            pattern: "languageMapping\\s*=\\s*\\[(.*?)]",
            in: page
        ) else {
            throw TranslationEngineError.decodingError("Missing languageMapping in Bing translator page")
        }
        let codes = codesRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \t\n\r\"")) }
        return codes.compactMap { code in
            guard !code.isEmpty else { return nil }
            return Language(code: code, name: LanguageCatalog.englishName(for: code))
        }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let page = try await fetchTranslatorPage()
        guard let abuseRaw = RegexHelper.firstGroup(
            pattern: "params_AbusePreventionHelper\\s*=\\s*\\[(\\d+),\"(\\w+)\",(\\d+)]",
            in: page
        ) else {
            throw TranslationEngineError.decodingError("Missing AbusePreventionHelper tokens")
        }
        let parts = abuseRaw.components(separatedBy: "\u{1F}")
        guard parts.count >= 2 else {
            throw TranslationEngineError.decodingError("Invalid AbusePreventionHelper tokens")
        }
        let key = parts[0]
        let token = parts[1]

        guard let iid = RegexHelper.firstGroup(pattern: "data-iid=\"(.*?)\"", in: page),
              let ig = RegexHelper.firstGroup(pattern: "IG:\"([A-F0-9]+)\"", in: page) else {
            throw TranslationEngineError.decodingError("Missing IID or IG token in Bing translator page")
        }

        let url = try buildURL(path: "ttranslatev3")
        let formBody = FormBody.build(fields: [
            ("fromLang", source ?? "auto-detect"),
            ("to", target),
            ("text", query),
            ("token", token),
            ("key", key)
        ])
        let headers = [
            "User-Agent": Self.userAgent,
            "Content-Type": "application/x-www-form-urlencoded"
        ]
        let items = try await http.sendJSON(
            [BingResponseItemDTO].self,
            url: url,
            method: "POST",
            headers: headers,
            body: formBody,
            queryItems: [
                URLQueryItem(name: "IG", value: ig),
                URLQueryItem(name: "IID", value: iid)
            ]
        )
        guard let first = items.first, let translated = first.translations.first else {
            throw TranslationEngineError.emptyTranslation
        }
        return Translation(
            translated.text,
            detectedLanguage: first.detectedLanguage.language
        )
    }
}

// MARK: - 17. Papago Engine (upstream PapagoEngine)

public final class PapagoEngine: TranslationEngine {
    public override var name: String { "Papago" }
    public override var defaultUrl: String { "https://papago.naver.com/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .disabled }

    private struct PapagoResponseDTO: Decodable {
        let delay: Int?
        let delaySmt: Int?
        let engineType: String?
        let srcLangType: String
        let tarLangType: String?
        let translatedText: String
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildURL(path: "")
        let page = try await http.sendString(url: url)
        let codes = RegexHelper.allFirstGroups(pattern: #"\\"LANG_(\w{2})\\""#, in: page)
        var seen = Set<String>()
        var result: [Language] = []
        for raw in codes {
            let lower = raw.lowercased()
            if seen.insert(lower).inserted {
                result.append(Language(code: lower, name: LanguageCatalog.englishName(for: lower)))
            }
        }
        return result
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "api/text/translation")
        let body = FormBody.build(fields: [
            ("source", source ?? "auto"),
            ("target", target),
            ("text", query)
        ])
        let response = try await http.sendJSON(
            PapagoResponseDTO.self,
            url: url,
            method: "POST",
            headers: ["Content-Type": "application/x-www-form-urlencoded"],
            body: body
        )
        return Translation(
            response.translatedText,
            detectedLanguage: response.srcLangType
        )
    }
}

// MARK: - Deterministic Mock Engine for Offline Simulator / UI Testing

/// Deterministic offline mock engine used when `--uitesting-mock-engines` launch argument is present.
public final class MockTranslationEngine: TranslationEngine {
    public let engineName: String
    private let scriptedReplyPrefix: String

    public init(
        name: String,
        settingsProvider: any EngineSettingsProvider,
        replyPrefix: String = "Translated"
    ) {
        self.engineName = name
        self.scriptedReplyPrefix = replyPrefix
        super.init(settingsProvider: settingsProvider)
    }

    public override var name: String { engineName }
    public override var defaultUrl: String { "https://mock.translate.you.local/" }
    public override var urlModifiable: Bool { true }
    public override var apiKeyState: ApiKeyState { .optional }
    public override var supportsAudio: Bool { true }

    public override func getLanguages() async throws -> [Language] {
        [
            Language(code: "ar", name: "Arabic"),
            Language(code: "de", name: "German"),
            Language(code: "en", name: "English"),
            Language(code: "es", name: "Spanish"),
            Language(code: "fr", name: "French"),
            Language(code: "it", name: "Italian"),
            Language(code: "ja", name: "Japanese"),
            Language(code: "ru", name: "Russian"),
            Language(code: "zh", name: "Chinese (Simplified)")
        ]
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let detected = source?.isEmpty == false ? source! : "en"
        let targetName = LanguageCatalog.englishName(for: target)
        let reply = "\(scriptedReplyPrefix) [\(engineName) \(detected)->\(target)]: \(query)"
        return Translation(
            reply,
            detectedLanguage: detected,
            transliterations: ["\(query) (pronunciation)"],
            definitions: [
                Definition(
                    type: "noun",
                    definition: "A translated meaning of '\(query)'",
                    example: "Example usage of \(query)",
                    synonym: "\(query)-synonym"
                )
            ],
            similar: ["\(query)-alt", "\(targetName) equivalent"],
            examples: ["This is an example sentence with \(query)."],
            alternativeTranslations: ["Alternative rendering of \(query)"]
        )
    }

    public override func getAudioFile(lang: String, query: String) async throws -> Data? {
        Data("mock-audio".utf8)
    }
}

// MARK: - Engine Registry (upstream TranslationEngines.getAllEngines)

public enum EngineRegistry {
    /// Returns all 19 translation engines in exact upstream order.
    public static func makeAllEngines(
        settingsProvider: any EngineSettingsProvider,
        transport: EngineTransport = .shared
    ) -> [TranslationEngine] {
        [
            MozhiEngine(settingsProvider: settingsProvider, transport: transport),
            LibreTranslateEngine(settingsProvider: settingsProvider, transport: transport),
            LingvaEngine(settingsProvider: settingsProvider, transport: transport),
            DeeplAuthenticatedFreeApiEngine(settingsProvider: settingsProvider, transport: transport),
            DeeplAuthenticatedPaidApiEngine(settingsProvider: settingsProvider, transport: transport),
            DeeplBrowserEngine(settingsProvider: settingsProvider, transport: transport),
            KagiEngine(settingsProvider: settingsProvider, transport: transport),
            MyMemoryEngine(settingsProvider: settingsProvider, transport: transport),
            YandexEngine(settingsProvider: settingsProvider, transport: transport),
            SimplyTranslateEngine(settingsProvider: settingsProvider, transport: transport),
            WikimediaMinTEngine(settingsProvider: settingsProvider, transport: transport),
            GlosbeEngine(settingsProvider: settingsProvider, transport: transport),
            ApertiumEngine(settingsProvider: settingsProvider, transport: transport),
            OneRingEngine(settingsProvider: settingsProvider, transport: transport),
            PonsEngine(settingsProvider: settingsProvider, transport: transport),
            LaraTranslateEngine(settingsProvider: settingsProvider, transport: transport),
            IcibaEngine(settingsProvider: settingsProvider, transport: transport),
            BingEngine(settingsProvider: settingsProvider, transport: transport),
            PapagoEngine(settingsProvider: settingsProvider, transport: transport)
        ]
    }

    /// Returns deterministic offline mock engines for UI testing.
    public static func makeMockEngines(
        settingsProvider: any EngineSettingsProvider,
        transport: EngineTransport = .shared
    ) -> [TranslationEngine] {
        [
            MockTranslationEngine(name: "Mozhi", settingsProvider: settingsProvider, replyPrefix: "Mozhi result"),
            MockTranslationEngine(name: "LibreTranslate", settingsProvider: settingsProvider, replyPrefix: "Libre result"),
            MockTranslationEngine(name: "Lingva", settingsProvider: settingsProvider, replyPrefix: "Lingva result")
        ]
    }

    public static var defaultEngineName: String { "Mozhi" }

    public static func makeAllEngineNames() -> [String] {
        [
            "Mozhi",
            "LibreTranslate",
            "Lingva",
            "DeepL (Authenticated, free API)",
            "DeepL (Authenticated, paid API)",
            "DeepL (Browser)",
            "Kagi",
            "MyMemory",
            "Yandex",
            "SimplyTranslate",
            "MinT",
            "Glosbe",
            "Apertium",
            "OneRing",
            "Pons",
            "LaraTranslate",
            "Iciba",
            "Bing",
            "Papago"
        ]
    }
}

// MARK: - Regex Helper

public enum RegexHelper {
    /// Returns first capture group (or whole match if no group). For multi-group patterns
    /// returns captured groups joined by U+001F unit separator.
    public static func firstGroup(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range) else { return nil }
        if match.numberOfRanges == 2 {
            return Range(match.range(at: 1), in: text).map { String(text[$0]) }
        }
        var groups: [String] = []
        for idx in 1..<match.numberOfRanges {
            if let r = Range(match.range(at: idx), in: text) {
                groups.append(String(text[r]))
            }
        }
        return groups.joined(separator: "\u{1F}")
    }

    public static func allFirstGroups(pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return [] }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, options: [], range: range)
        return matches.compactMap { match in
            guard match.numberOfRanges > 1,
                  let r = Range(match.range(at: 1), in: text) else { return nil }
            return String(text[r])
        }
    }
}
