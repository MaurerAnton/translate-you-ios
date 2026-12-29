// SPDX-License-Identifier: GPL-3.0-only

import Foundation

// MARK: - 6. MyMemory Engine (upstream MMEngine)

public final class MyMemoryEngine: TranslationEngine {
    public override var name: String { "MyMemory" }
    public override var defaultUrl: String { "https://api.mymemory.translated.net/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .optional }

    private struct MMResponseDataDTO: Decodable {
        let match: Double?
        let translatedText: String
        let detectedLanguage: String?
    }

    private struct MMTranslationResponseDTO: Decodable {
        let exceptionCode: Int?
        let mtLangSupported: Bool?
        let quotaFinished: Bool?
        let responseData: MMResponseDataDTO?
        let responseDetails: String?
        let responseStatus: Int?

        enum CodingKeys: String, CodingKey {
            case exceptionCode = "exception_code"
            case mtLangSupported, quotaFinished, responseData, responseDetails, responseStatus
        }
    }

    public override func getLanguages() async throws -> [Language] {
        let rawPairs: [(String, String)] = [
            ("am-ET", "Amharic"), ("ar-SA", "Arabic"), ("be-BY", "Bielarus"),
            ("bem-ZM", "Bemba"), ("bi-VU", "Bislama"), ("bjs-BB", "Bajan"),
            ("bn-IN", "Bengali"), ("bo-CN", "Tibetan"), ("br-FR", "Breton"),
            ("bs-BA", "Bosnian"), ("ca-ES", "Catalan"), ("cop-EG", "Coptic"),
            ("cs-CZ", "Czech"), ("cy-GB", "Welsh"), ("da-DK", "Danish"),
            ("dz-BT", "Dzongkha"), ("de-DE", "German"), ("dv-MV", "Maldivian"),
            ("el-GR", "Greek"), ("en-GB", "English"), ("es-ES", "Spanish"),
            ("et-EE", "Estonian"), ("eu-ES", "Basque"), ("fa-IR", "Persian"),
            ("fi-FI", "Finnish"), ("fn-FNG", "Fanagalo"), ("fo-FO", "Faroese"),
            ("fr-FR", "French"), ("gl-ES", "Galician"), ("gu-IN", "Gujarati"),
            ("ha-NE", "Hausa"), ("he-IL", "Hebrew"), ("hi-IN", "Hindi"),
            ("hr-HR", "Croatian"), ("hu-HU", "Hungarian"), ("id-ID", "Indonesian"),
            ("is-IS", "Icelandic"), ("it-IT", "Italian"), ("ja-JP", "Japanese"),
            ("kk-KZ", "Kazakh"), ("km-KM", "Khmer"), ("kn-IN", "Kannada"),
            ("ko-KR", "Korean"), ("ku-TR", "Kurdish"), ("ky-KG", "Kyrgyz"),
            ("la-VA", "Latin"), ("lo-LA", "Lao"), ("lv-LV", "Latvian"),
            ("men-SL", "Mende"), ("mg-MG", "Malagasy"), ("mi-NZ", "Maori"),
            ("ms-MY", "Malay"), ("mt-MT", "Maltese"), ("my-MM", "Burmese"),
            ("ne-NP", "Nepali"), ("niu-NU", "Niuean"), ("nl-NL", "Dutch"),
            ("no-NO", "Norwegian"), ("ny-MW", "Nyanja"), ("or-IN", "Odia"),
            ("pa-IN", "Panjabi"), ("pau-PW", "Palauan"), ("pl-PL", "Polish"),
            ("pt-PT", "Portuguese"), ("rn-BI", "Kirundi"), ("ro-RO", "Romanian"),
            ("ru-RU", "Russian"), ("sg-CF", "Sango"), ("si-LK", "Sinhala"),
            ("sk-SK", "Slovak"), ("sm-WS", "Samoan"), ("sa-IN", "Sanskrit"),
            ("sat-IN", "Santali"), ("sn-ZW", "Shona"), ("so-SO", "Somali"),
            ("sq-AL", "Albanian"), ("sr-RS", "Serbian"), ("sv-SE", "Swedish"),
            ("sw-SZ", "Swahili"), ("ta-LK", "Tamil"), ("te-IN", "Telugu"),
            ("tet-TL", "Tetum"), ("tg-TJ", "Tajik"), ("th-TH", "Thai"),
            ("ti-TI", "Tigrinya"), ("tk-TM", "Turkmen"), ("tl-PH", "Tagalog"),
            ("tn-BW", "Tswana"), ("to-TO", "Tongan"), ("tr-TR", "Turkish"),
            ("uk-UA", "Ukrainian"), ("ur-PK", "Pakistani"), ("uz-UZ", "Uzbek"),
            ("vi-VN", "Vietnamese"), ("wo-SN", "Wolof"), ("xh-ZA", "Xhosa"),
            ("yi-YD", "Yiddish"), ("zu-ZA", "Zulu")
        ]
        return rawPairs.map { pair in
            let code = pair.0.split(separator: "-").first.map(String.init) ?? pair.0
            return Language(code: code, name: pair.1)
        }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "get")
        let apiKey = configuredApiKey?.isEmpty == false ? configuredApiKey : nil
        let langPair = "\(source ?? "Autodetect")|\(target)"
        var items: [URLQueryItem] = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "langpair", value: langPair)
        ]
        if let apiKey {
            items.append(URLQueryItem(name: "key", value: apiKey))
        }
        let response = try await http.sendJSON(MMTranslationResponseDTO.self, url: url, method: "GET", queryItems: items)
        if response.quotaFinished == true {
            throw TranslationEngineError.serverError(statusCode: 429, message: response.responseDetails ?? "MyMemory quota exceeded")
        }
        return Translation(
            response.responseData?.translatedText ?? "",
            detectedLanguage: response.responseData?.detectedLanguage
        )
    }
}

// MARK: - 7. Yandex Engine (upstream YandexEngine)

public final class YandexEngine: TranslationEngine {
    public override var name: String { "Yandex" }
    public override var defaultUrl: String { "https://translate.yandex.net/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .disabled }

    private struct YandexResponseDTO: Decodable {
        let code: Int
        let lang: String
        let text: [String]
    }

    private static let yandexLanguagesJSON = """
    {"af":"Afrikaans","sq":"Albanian","am":"Amharic","ar":"Arabic","hy":"Armenian","az":"Azerbaijani","ba":"Bashkir","eu":"Basque","be":"Belarusian","bn":"Bengali","bs":"Bosnian","bg":"Bulgarian","my":"Burmese","ca":"Catalan","ceb":"Cebuano","zh":"Chinese","cv":"Chuvash","hr":"Croatian","cs":"Czech","da":"Danish","nl":"Dutch","sjn":"Elvish (Sindarin)","emj":"Emoji","en":"English","eo":"Esperanto","et":"Estonian","fi":"Finnish","fr":"French","gl":"Galician","ka":"Georgian","de":"German","el":"Greek","gu":"Gujarati","ht":"Haitian","he":"Hebrew","mrj":"Hill Mari","hi":"Hindi","hu":"Hungarian","is":"Icelandic","id":"Indonesian","ga":"Irish","it":"Italian","ja":"Japanese","jv":"Javanese","kn":"Kannada","kk":"Kazakh","kazlat":"Kazakh (Latin)","km":"Khmer","kv":"Komi","ko":"Korean","ky":"Kyrgyz","lo":"Lao","la":"Latin","lv":"Latvian","lt":"Lithuanian","lb":"Luxembourgish","mk":"Macedonian","mg":"Malagasy","ms":"Malay","ml":"Malayalam","mt":"Maltese","mi":"Maori","mr":"Marathi","mhr":"Mari","mn":"Mongolian","ne":"Nepali","no":"Norwegian","os":"Ossetian","pap":"Papiamento","fa":"Persian","pl":"Polish","pt":"Portuguese","pt-BR":"Portuguese (Brazilian)","pa":"Punjabi","ro":"Romanian","ru":"Russian","gd":"Scottish Gaelic","sr":"Serbian","sr-Latn":"Serbian (Latin)","si":"Sinhalese","sk":"Slovak","sl":"Slovenian","es":"Spanish","su":"Sundanese","sw":"Swahili","sv":"Swedish","tl":"Tagalog","tg":"Tajik","ta":"Tamil","tt":"Tatar","te":"Telugu","th":"Thai","tr":"Turkish","tyv":"Tuvan","udm":"Udmurt","uk":"Ukrainian","ur":"Urdu","uz":"Uzbek","uzbcyr":"Uzbek (Cyrillic)","vi":"Vietnamese","cy":"Welsh","xh":"Xhosa","sah":"Yakut","yi":"Yiddish","zu":"Zulu"}
    """

    private static let cachedLanguages: [Language] = {
        guard let data = yandexLanguagesJSON.data(using: .utf8),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else {
            return []
        }
        return dict.map { Language(code: $0.key, name: $0.value) }
    }()

    public override func getLanguages() async throws -> [Language] {
        Self.cachedLanguages
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "api/v1/tr.json/translate")
        let lang = source == nil ? target : "\(source!)-\(target)"
        let uuid = UUID().uuidString.replacingOccurrences(of: "-", with: "") + "-0-0"
        let items = [
            URLQueryItem(name: "lang", value: lang),
            URLQueryItem(name: "text", value: query),
            URLQueryItem(name: "srv", value: "android"),
            URLQueryItem(name: "sid", value: uuid)
        ]
        let response = try await http.sendJSON(YandexResponseDTO.self, url: url, method: "POST", queryItems: items)
        guard let first = response.text.first, !first.isEmpty else {
            throw TranslationEngineError.emptyTranslation
        }
        let detected = response.lang.split(separator: "-").last.map(String.init)
        return Translation(first, detectedLanguage: detected)
    }
}

// MARK: - 8. SimplyTranslate Engine (upstream STEngine)

public final class SimplyTranslateEngine: TranslationEngine {
    public override var name: String { "SimplyTranslate" }
    public override var defaultUrl: String { "https://simplytranslate.org/" }
    public override var urlModifiable: Bool { true }
    public override var apiKeyState: ApiKeyState { .disabled }
    public override var supportsAudio: Bool { true }
    public override var supportedModels: [String] { ["iciba", "google", "reverso"] }

    private struct STAbbreviationDTO: Decodable {
        let definition: String?
    }

    private struct STDefinitionDTO: Decodable {
        let abbreviation: [STAbbreviationDTO]?
    }

    private struct STTranslationResponseDTO: Decodable {
        let definitions: STDefinitionDTO?
        let pronunciation: String?
        let sourceLanguage: String?
        let translatedText: String

        enum CodingKeys: String, CodingKey {
            case definitions, pronunciation
            case sourceLanguage = "source_language"
            case translatedText = "translated_text"
        }
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildURL(path: "api/target_languages/")
        let map = try await http.sendJSON(
            [String: String].self,
            url: url,
            queryItems: [URLQueryItem(name: "engine", value: effectiveModel)]
        )
        return map.map { Language(code: $0.key, name: $0.value) }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "api/translate/")
        let items = [
            URLQueryItem(name: "engine", value: effectiveModel),
            URLQueryItem(name: "from", value: source ?? "auto"),
            URLQueryItem(name: "to", value: target),
            URLQueryItem(name: "text", value: query)
        ]
        let response = try await http.sendJSON(STTranslationResponseDTO.self, url: url, queryItems: items)
        let transliterations: [String]? = {
            if let pron = response.pronunciation, !pron.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return [pron]
            }
            return nil
        }()
        return Translation(
            response.translatedText,
            detectedLanguage: response.sourceLanguage,
            transliterations: transliterations
        )
    }

    public override func getAudioFile(lang: String, query: String) async throws -> Data? {
        let url = try buildURL(path: "api/tts")
        return try await http.sendBytes(
            url: url,
            queryItems: [
                URLQueryItem(name: "engine", value: effectiveModel),
                URLQueryItem(name: "lang", value: lang),
                URLQueryItem(name: "text", value: query)
            ]
        )
    }
}

// MARK: - 9. Wikimedia MinT Engine (upstream WmEngine)

public final class WikimediaMinTEngine: TranslationEngine {
    public override var name: String { "MinT" }
    public override var defaultUrl: String { "https://translate.wmcloud.org/" }
    public override var urlModifiable: Bool { true }
    public override var apiKeyState: ApiKeyState { .disabled }
    public override var supportsLanguageDetection: Bool { false }

    private struct WmTranslationRequestDTO: Encodable {
        let text: String
    }

    private struct WmTranslationResponseDTO: Decodable {
        let model: String?
        let sourceLanguage: String?
        let targetLanguage: String?
        let translation: String
        let translationTime: Double?

        enum CodingKeys: String, CodingKey {
            case model, translation
            case sourceLanguage = "sourcelanguage"
            case targetLanguage = "targetlanguage"
            case translationTime = "translationtime"
        }
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildURL(path: "api/languages")
        let dict = try await http.sendJSON([String: [String: [String]]].self, url: url)
        return dict.keys.map { code in
            Language(code: code, name: LanguageCatalog.englishName(for: code))
        }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        guard let source, !source.isEmpty else {
            throw TranslationEngineError.unsupportedLanguage(.auto)
        }
        let src = PathEncoding.encode(source)
        let tgt = PathEncoding.encode(target)
        let url = try buildURL(path: "api/translate/\(src)/\(tgt)")
        let response = try await http.sendJSONBody(
            WmTranslationResponseDTO.self,
            url: url,
            method: "POST",
            bodyObject: WmTranslationRequestDTO(text: query)
        )
        return Translation(response.translation)
    }
}

// MARK: - 10. Glosbe Engine (upstream GlEngine)

public final class GlosbeEngine: TranslationEngine {
    public override var name: String { "Glosbe" }
    public override var defaultUrl: String { "https://translator-api.glosbe.com/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .disabled }
    public override var supportsLanguageDetection: Bool { false }

    private struct GlLanguageDTO: Decodable {
        let code: String
        let isoCode: String
        let name: String
        let alternativeNames: [String]

        enum CodingKeys: String, CodingKey {
            case code, name, alternativeNames
            case isoCode = "iso693_3"
        }
    }

    private struct GlLanguagesResponseDTO: Decodable {
        let popularLanguages: [GlLanguageDTO]
        let otherLanguages: [GlLanguageDTO]
    }

    private struct GlTranslationResponseDTO: Decodable {
        let input: String?
        let translation: String
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildAbsoluteURL("https://iapi.glosbe.com/iapi3/languages")
        let response = try await http.sendJSON(GlLanguagesResponseDTO.self, url: url)
        return response.popularLanguages.map { Language(code: $0.code, name: $0.name) }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        guard let source, !source.isEmpty else {
            throw TranslationEngineError.unsupportedLanguage(.auto)
        }
        let url = try buildURL(path: "translateByLangDetect")
        let body = Data(query.utf8)
        let headers = ["Content-Type": "text/plain; charset=utf-8"]
        let response = try await http.sendJSON(
            GlTranslationResponseDTO.self,
            url: url,
            method: "POST",
            headers: headers,
            body: body,
            queryItems: [
                URLQueryItem(name: "sourceLang", value: source),
                URLQueryItem(name: "targetLang", value: target)
            ]
        )
        return Translation(response.translation)
    }
}
