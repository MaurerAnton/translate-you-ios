// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import CryptoKit

// MARK: - 11. Apertium Engine (upstream ApEngine)

public final class ApertiumEngine: TranslationEngine {
    public override var name: String { "Apertium" }
    public override var defaultUrl: String { "https://apertium.org/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .disabled }
    public override var supportsLanguageDetection: Bool { false }

    private struct ApertiumLanguagePairDTO: Decodable {
        let sourceLanguage: String
        let targetLanguage: String
    }

    private struct ApertiumLanguagesResponseDTO: Decodable {
        let responseData: [ApertiumLanguagePairDTO]
    }

    private struct ApertiumResponseDataDTO: Decodable {
        let translatedText: String
    }

    private struct ApertiumResponseDTO: Decodable {
        let responseData: ApertiumResponseDataDTO
        let responseStatus: Int?
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildURL(path: "apy/listPairs")
        let response = try await http.sendJSON(ApertiumLanguagesResponseDTO.self, url: url)
        let codes3 = response.responseData.flatMap { [$0.sourceLanguage, $0.targetLanguage] }
        var seen = Set<String>()
        var result: [Language] = []
        for code3 in codes3 {
            guard let code2 = LanguageCatalog.iso3ToIso2[code3.lowercased()] else { continue }
            if seen.insert(code2).inserted {
                result.append(Language(code: code2, name: LanguageCatalog.englishName(for: code2)))
            }
        }
        return result
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        guard let source, let source3 = LanguageCatalog.iso2ToIso3[source.lowercased()] else {
            throw TranslationEngineError.unsupportedLanguage(source.map { Language(code: $0, name: LanguageCatalog.englishName(for: $0)) } ?? .auto)
        }
        guard let target3 = LanguageCatalog.iso2ToIso3[target.lowercased()] else {
            throw TranslationEngineError.unsupportedLanguage(Language(code: target, name: LanguageCatalog.englishName(for: target)))
        }
        let url = try buildURL(path: "apy/translate")
        let boundary = "Boundary-\(UUID().uuidString)"
        let multipart = MultipartBody.build(
            boundary: boundary,
            fields: [
                ("langpair", "\(source3)|\(target3)"),
                ("q", query),
                ("markUnknown", "no"),
                ("prefs", "")
            ]
        )
        let response = try await http.sendJSON(
            ApertiumResponseDTO.self,
            url: url,
            method: "POST",
            headers: ["Content-Type": multipart.contentType],
            body: multipart.data
        )
        return Translation(response.responseData.translatedText)
    }
}

// MARK: - 12. OneRing Engine (upstream OneRingEngine)

public final class OneRingEngine: TranslationEngine {
    public override var name: String { "OneRing" }
    public override var defaultUrl: String { "https://your.instance.domain/" }
    public override var urlModifiable: Bool { true }
    public override var apiKeyState: ApiKeyState { .optional }
    public override var supportedModels: [String] {
        [
            "google_translate",
            "deepl",
            "deepl_translate",
            "fb_mbart50",
            "koboldapi_translate",
            "openai_chat",
            "t5_mt",
            "multi_sources",
            "gemini_chat",
            "bloomz",
            "opus_mt",
            "lingvanex",
            "no_translate",
            "fb_nllb_translate",
            "libre_translate",
            "use_mid_lang",
            "no_translate2",
            "vsegpt_chat",
            "fb_nllb_ctranslate2"
        ]
    }

    private struct OneRingResponseDTO: Decodable {
        let result: String
        let cache: Bool?
    }

    public override func getLanguages() async throws -> [Language] {
        LanguageCatalog.sortedUnique()
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "translate")
        var items: [URLQueryItem] = [
            URLQueryItem(name: "text", value: query),
            URLQueryItem(name: "from_lang", value: source ?? ""),
            URLQueryItem(name: "to_lang", value: target),
            URLQueryItem(name: "translator_plugin", value: effectiveModel)
        ]
        if let key = configuredApiKey, !key.isEmpty {
            items.append(URLQueryItem(name: "api_key", value: key))
        }
        let response = try await http.sendJSON(OneRingResponseDTO.self, url: url, method: "GET", queryItems: items)
        return Translation(response.result)
    }
}

// MARK: - 13. PONS Engine (upstream PonsEngine)

public final class PonsEngine: TranslationEngine {
    public override var name: String { "Pons" }
    public override var defaultUrl: String { "https://api.pons.com/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .disabled }

    private struct PonsLanguageDTO: Decodable {
        let dir: String
        let display: String
    }

    private struct PonsLanguagesDTO: Decodable {
        let languages: [String: PonsLanguageDTO]
    }

    private struct PonsDataDTO: Codable {
        let sourceLanguage: String?
        let targetLanguage: String?
        let text: String
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildURL(path: "text-translation-web/v4/languages")
        let response = try await http.sendJSON(
            PonsLanguagesDTO.self,
            url: url,
            queryItems: [URLQueryItem(name: "locale", value: "en")]
        )
        return response.languages.map { Language(code: $0.key, name: $0.value.display) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "text-translation-web/v4/translate")
        let body = PonsDataDTO(sourceLanguage: source, targetLanguage: target, text: query)
        let response = try await http.sendJSONBody(
            PonsDataDTO.self,
            url: url,
            method: "POST",
            bodyObject: body,
            queryItems: [URLQueryItem(name: "locale", value: "en")]
        )
        return Translation(response.text, detectedLanguage: response.sourceLanguage)
    }
}

// MARK: - 14. LaraTranslate Engine (upstream LaEngine)

public final class LaraTranslateEngine: TranslationEngine {
    public override var name: String { "LaraTranslate" }
    public override var defaultUrl: String { "https://webapi.laratranslate.com/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .disabled }

    private struct LaraLanguagesResponseDTO: Decodable {
        let languages: [String: String]
    }

    private struct LaraTranslateRequestDTO: Encodable {
        let q: String
        let source: String
        let target: String
    }

    private struct LaraTranslateContentDTO: Decodable {
        let sourceLanguage: String
        let translation: String

        enum CodingKeys: String, CodingKey {
            case sourceLanguage = "source_language"
            case translation
        }
    }

    private struct LaraTranslateResponseDTO: Decodable {
        let content: LaraTranslateContentDTO
        let status: Int
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildAbsoluteURL("https://laratranslate.com/locales/en/common.json")
        let response = try await http.sendJSON(LaraLanguagesResponseDTO.self, url: url)
        return response.languages.map { Language(code: $0.key, name: $0.value) }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "translate")
        let body = LaraTranslateRequestDTO(q: query, source: source ?? "", target: target)
        let response = try await http.sendJSONBody(
            LaraTranslateResponseDTO.self,
            url: url,
            method: "POST",
            bodyObject: body
        )
        if response.status != 200 {
            throw TranslationEngineError.serverError(statusCode: response.status, message: "Received error response from LaraTranslate.")
        }
        return Translation(response.content.translation, detectedLanguage: response.content.sourceLanguage)
    }
}

// MARK: - 15. Iciba Engine (upstream IcibaEngine)

public final class IcibaEngine: TranslationEngine {
    public override var name: String { "Iciba" }
    public override var defaultUrl: String { "https://dictionary.iciba.com/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .disabled }

    private struct IcibaRequestDTO: Encodable {
        let from: String
        let to: String
        let textList: [String]
    }

    private struct IcibaDataDTO: Decodable {
        let errNo: Int
        let from: String
        let out: String
        let text: String
        let to: String
        let ttsLan: Int
        let ttsLanFrom: Int

        enum CodingKeys: String, CodingKey {
            case errNo = "err_no"
            case from, out, text, to, ttsLan, ttsLanFrom
        }
    }

    private struct IcibaResponseDTO: Decodable {
        let code: Int
        let data: [IcibaDataDTO]
        let msg: String
    }

    private let staticSecret = "7ece94d9f9c202b0d2ec557dg4r9bc"

    public override func getLanguages() async throws -> [Language] {
        let url = try buildAbsoluteURL("https://ifanyi.iciba.com/index.php")
        let raw = try await http.sendJSON(
            [String: [String: String]].self,
            url: url,
            queryItems: [
                URLQueryItem(name: "c", value: "trans"),
                URLQueryItem(name: "m", value: "getLanguage"),
                URLQueryItem(name: "q", value: "0"),
                URLQueryItem(name: "type", value: "en")
            ]
        )
        var seen = Set<String>()
        var result: [Language] = []
        for dict in raw.values {
            for code in dict.keys {
                let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                let lower = trimmed.lowercased()
                if seen.insert(lower).inserted {
                    result.append(Language(code: lower, name: LanguageCatalog.englishName(for: lower)))
                }
            }
        }
        return result
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let now = String(Int64(Date().timeIntervalSince1970 * 1000))
        let signature = computeSignature(timestamp: now)
        let url = try buildURL(path: "dictionary/fy/batch")
        let queryItems: [URLQueryItem] = [
            URLQueryItem(name: "client", value: "6"),
            URLQueryItem(name: "key", value: "1000006"),
            URLQueryItem(name: "timestamp", value: now),
            URLQueryItem(name: "signature", value: signature)
        ]
        let req = IcibaRequestDTO(from: source ?? "auto", to: target, textList: [query])
        let response = try await http.sendJSONBody(
            IcibaResponseDTO.self,
            url: url,
            method: "POST",
            bodyObject: req,
            queryItems: queryItems
        )
        guard let first = response.data.first else {
            throw TranslationEngineError.emptyTranslation
        }
        return Translation(first.out, detectedLanguage: first.from)
    }

    /// Computes md5("/dictionary/fy/batch" + "6" + "1000006" + timestamp + staticSecret)
    /// preserving exact upstream concatenation including `staticSecret` string.
    public func computeSignature(timestamp: String) -> String {
        let input = "/dictionary/fy/batch" + "6" + "1000006" + timestamp + staticSecret
        let digest = Insecure.MD5.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
