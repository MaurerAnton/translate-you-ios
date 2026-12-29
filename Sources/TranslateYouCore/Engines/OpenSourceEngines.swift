// SPDX-License-Identifier: GPL-3.0-only

import Foundation

// MARK: - 1. Mozhi Engine (upstream MhEngine)

public final class MozhiEngine: TranslationEngine {
    public override var name: String { "Mozhi" }
    public override var defaultUrl: String { "https://mozhi.aryak.me/" }
    public override var urlModifiable: Bool { true }
    public override var apiKeyState: ApiKeyState { .disabled }
    public override var supportsAudio: Bool { true }
    public override var supportedModels: [String] {
        ["google", "libre", "reverso", "deepl", "duckduckgo", "mymemory", "watson", "yandex"]
    }

    private let transliterationFailedPattern = #"Direction '\w{2}' is not supported"#
    private let bracketRegex = try! NSRegularExpression(pattern: "[<>]")

    private struct MhLanguageDTO: Decodable {
        let id: String
        let name: String

        enum CodingKeys: String, CodingKey {
            case id = "Id"
            case name = "Name"
        }
    }

    private struct WordChoiceDTO: Decodable {
        let definition: String?
        let example: String?
        let word: String?
        let examplesSource: [String]?
        let examplesTarget: [String]?

        enum CodingKeys: String, CodingKey {
            case definition, example, word
            case examplesSource = "examples_source"
            case examplesTarget = "examples_target"
        }
    }

    private struct MhTranslationResponseDTO: Decodable {
        let pronunciation: String?
        let detected: String?
        let translatedText: String
        let sourceSynonyms: [String]?
        let sourceTransliteration: String?
        let targetSynonyms: [String]?
        let targetTransliteration: String?
        let wordChoices: [WordChoiceDTO]?

        enum CodingKeys: String, CodingKey {
            case pronunciation, detected
            case translatedText = "translated-text"
            case sourceSynonyms = "source_synonyms"
            case sourceTransliteration = "source_transliteration"
            case targetSynonyms = "target_synonyms"
            case targetTransliteration = "target_transliteration"
            case wordChoices = "word_choices"
        }
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildURL(path: "api/target_languages/")
        let items = try await http.sendJSON(
            [MhLanguageDTO].self,
            url: url,
            method: "GET",
            queryItems: [URLQueryItem(name: "engine", value: effectiveModel)]
        )
        return items.map { Language(code: $0.id, name: $0.name) }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "api/translate/")
        let boundary = "Boundary-\(UUID().uuidString)"
        let sourceShort = source.map { String($0.prefix(2)) } ?? "auto"
        let targetShort = String(target.prefix(2))
        let multipart = MultipartBody.build(
            boundary: boundary,
            fields: [
                ("engine", effectiveModel),
                ("from", sourceShort),
                ("to", targetShort),
                ("text", query)
            ]
        )
        let headers = ["Content-Type": multipart.contentType]
        let response = try await http.sendJSON(
            MhTranslationResponseDTO.self,
            url: url,
            method: "POST",
            headers: headers,
            body: multipart.data
        )

        let rawTransliterations: [String] = [
            response.sourceTransliteration ?? "",
            response.targetTransliteration ?? ""
        ]
        let filteredTransliterations = rawTransliterations.filter { item in
            guard !item.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
            return item.range(of: transliterationFailedPattern, options: .regularExpression) == nil
        }

        let choices = response.wordChoices ?? []
        let definitions: [Definition]? = choices.isEmpty ? nil : choices.map { choice in
            Definition(
                definition: (choice.definition?.isEmpty == false) ? choice.definition : nil,
                example: (choice.example?.isEmpty == false) ? choice.example : nil
            )
        }
        let examples: [String]? = {
            let flattened = choices.flatMap { ($0.examplesSource ?? []) + ($0.examplesTarget ?? []) }
            let cleaned = flattened.map { self.stripBrackets($0) }
            return cleaned.isEmpty ? nil : cleaned
        }()

        return Translation(
            response.translatedText,
            detectedLanguage: (response.detected?.isEmpty == false) ? response.detected : nil,
            transliterations: filteredTransliterations.isEmpty ? nil : filteredTransliterations,
            definitions: definitions,
            similar: response.targetSynonyms?.isEmpty == false ? response.targetSynonyms : nil,
            examples: examples
        )
    }

    public override func getAudioFile(lang: String, query: String) async throws -> Data? {
        let url = try buildURL(path: "api/tts")
        return try await http.sendBytes(
            url: url,
            method: "GET",
            queryItems: [
                URLQueryItem(name: "engine", value: "google"),
                URLQueryItem(name: "lang", value: lang),
                URLQueryItem(name: "text", value: query)
            ]
        )
    }

    private func stripBrackets(_ text: String) -> String {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return bracketRegex.stringByReplacingMatches(in: text, range: range, withTemplate: "")
    }
}

// MARK: - 2. LibreTranslate Engine (upstream LTEngine)

public final class LibreTranslateEngine: TranslationEngine {
    public override var name: String { "LibreTranslate" }
    public override var defaultUrl: String { "https://libretranslate.com/" }
    public override var urlModifiable: Bool { true }
    public override var apiKeyState: ApiKeyState { .optional }

    private struct LTLanguageDTO: Decodable {
        let code: String?
        let name: String?
        let targets: [String]?
    }

    private struct LTDetectedLanguageDTO: Decodable {
        let language: String?
    }

    private struct LTTranslationDTO: Decodable {
        let translatedText: String
        let detectedLanguage: LTDetectedLanguageDTO?
        let alternatives: [String]?
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildURL(path: "languages")
        let items = try await http.sendJSON([LTLanguageDTO].self, url: url)
        return items.compactMap { dto in
            guard let code = dto.code, let name = dto.name else { return nil }
            return Language(code: code, name: name)
        }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "translate")
        let items: [URLQueryItem] = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "source", value: source ?? "auto"),
            URLQueryItem(name: "target", value: target),
            URLQueryItem(name: "api_key", value: configuredApiKey),
            URLQueryItem(name: "format", value: "text"),
            URLQueryItem(name: "alternatives", value: "3")
        ]
        let response = try await http.sendJSON(LTTranslationDTO.self, url: url, method: "POST", queryItems: items)
        return Translation(
            response.translatedText,
            detectedLanguage: response.detectedLanguage?.language,
            alternativeTranslations: (response.alternatives?.isEmpty == false) ? response.alternatives : nil
        )
    }
}

// MARK: - 3. Lingva Engine (upstream LVEngine)

public final class LingvaEngine: TranslationEngine {
    public override var name: String { "Lingva" }
    public override var defaultUrl: String { "https://lingva.ml/" }
    public override var urlModifiable: Bool { true }
    public override var apiKeyState: ApiKeyState { .disabled }
    public override var supportsAudio: Bool { true }

    private struct LvLanguageListDTO: Decodable {
        let languages: [Language]
    }

    private struct LVOtherInfoDTO: Decodable {
        let definition: String?
        let example: String?
        let synonyms: [String]?
    }

    private struct LVDefinitionDTO: Decodable {
        let list: [LVOtherInfoDTO]?
        let type: String?
    }

    private struct LVPronunciationDTO: Decodable {
        let query: String?
    }

    private struct LVTranslationInfoDTO: Decodable {
        let definitions: [LVDefinitionDTO]?
        let examples: [String]?
        let pronunciation: LVPronunciationDTO?
        let similar: [String]?
        let detectedSource: String?
    }

    private struct LVTranslationResponseDTO: Decodable {
        let info: LVTranslationInfoDTO?
        let translation: String
    }

    private struct LVAudioResponseDTO: Decodable {
        let audio: [Int]
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildURL(path: "api/v1/languages")
        let response = try await http.sendJSON(LvLanguageListDTO.self, url: url)
        // First language is "auto" language; upstream drops element 0.
        guard response.languages.count > 1 else { return response.languages }
        return Array(response.languages.dropFirst())
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let sanitizedQuery = query.replacingOccurrences(of: "/", with: "")
        let src = PathEncoding.encode(source ?? "auto")
        let tgt = PathEncoding.encode(target)
        let q = PathEncoding.encode(sanitizedQuery)
        let url = try buildURL(path: "api/v1/\(src)/\(tgt)/\(q)")
        let response = try await http.sendJSON(LVTranslationResponseDTO.self, url: url)

        let transliterations: [String]? = {
            guard let pron = response.info?.pronunciation?.query, !pron.isEmpty else { return nil }
            return [pron]
        }()

        let definitions: [Definition]? = response.info?.definitions?.map { item in
            let firstInfo = item.list?.first
            return Definition(
                type: item.type,
                definition: firstInfo?.definition,
                example: firstInfo?.example,
                synonym: firstInfo?.synonyms?.first
            )
        }

        return Translation(
            response.translation,
            detectedLanguage: response.info?.detectedSource,
            transliterations: transliterations,
            definitions: definitions?.isEmpty == false ? definitions : nil,
            similar: response.info?.similar?.isEmpty == false ? response.info?.similar : nil,
            examples: response.info?.examples?.isEmpty == false ? response.info?.examples : nil
        )
    }

    public override func getAudioFile(lang: String, query: String) async throws -> Data? {
        let l = PathEncoding.encode(lang)
        let q = PathEncoding.encode(query)
        let url = try buildURL(path: "api/v1/audio/\(l)/\(q)")
        let response = try await http.sendJSON(LVAudioResponseDTO.self, url: url)
        return Data(response.audio.map { UInt8(truncatingIfNeeded: $0) })
    }
}

// MARK: - 4. DeepL Authenticated (Free & Paid) + DeepL Browser

public class DeeplAuthenticatedEngine: TranslationEngine {
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .required }

    private struct DeeplLanguageDTO: Decodable {
        let language: String
        let name: String
    }

    private struct DeeplTranslationItemDTO: Decodable {
        let detectedSourceLanguage: String
        let text: String

        enum CodingKeys: String, CodingKey {
            case detectedSourceLanguage = "detected_source_language"
            case text
        }
    }

    private struct DeeplTranslationResponseDTO: Decodable {
        let translations: [DeeplTranslationItemDTO]
    }

    private func authHeader() throws -> String {
        guard let key = configuredApiKey, !key.isEmpty else {
            throw TranslationEngineError.missingApiKey
        }
        return "DeepL-Auth-Key \(key)"
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildURL(path: "v2/languages")
        let headers = ["Authorization": try authHeader()]
        let items = try await http.sendJSON([DeeplLanguageDTO].self, url: url, headers: headers)
        return items.map { Language(code: $0.language.lowercased(), name: $0.name) }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "v2/translate")
        let headers = ["Authorization": try authHeader()]
        let queryItems: [URLQueryItem] = [
            URLQueryItem(name: "source_lang", value: source?.uppercased() ?? ""),
            URLQueryItem(name: "target_lang", value: target.uppercased()),
            URLQueryItem(name: "text", value: query)
        ]
        let response = try await http.sendJSON(
            DeeplTranslationResponseDTO.self,
            url: url,
            method: "POST",
            headers: headers,
            queryItems: queryItems
        )
        guard let first = response.translations.first else {
            throw TranslationEngineError.emptyTranslation
        }
        return Translation(first.text, detectedLanguage: first.detectedSourceLanguage)
    }
}

public final class DeeplAuthenticatedFreeApiEngine: DeeplAuthenticatedEngine {
    public override var name: String { "DeepL (Authenticated, free API)" }
    public override var defaultUrl: String { "https://api-free.deepl.com/" }
}

public final class DeeplAuthenticatedPaidApiEngine: DeeplAuthenticatedEngine {
    public override var name: String { "DeepL (Authenticated, paid API)" }
    public override var defaultUrl: String { "https://api.deepl.com/" }
}

public final class DeeplBrowserEngine: TranslationEngine {
    public override var name: String { "DeepL (Browser)" }
    public override var defaultUrl: String { "https://oneshot-free.www.deepl.com/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .disabled }

    private struct DeeplWebRequest: Encodable {
        let text: [String]
        let targetLang: String
        let sourceLang: String?

        enum CodingKeys: String, CodingKey {
            case text
            case targetLang = "target_lang"
            case sourceLang = "source_lang"
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(text, forKey: .text)
            try container.encode(targetLang, forKey: .targetLang)
            if let sourceLang {
                try container.encode(sourceLang, forKey: .sourceLang)
            }
        }
    }

    private struct DeeplTranslationItemDTO: Decodable {
        let detectedSourceLanguage: String
        let text: String

        enum CodingKeys: String, CodingKey {
            case detectedSourceLanguage = "detected_source_language"
            case text
        }
    }

    private struct DeeplResponseDTO: Decodable {
        let translations: [DeeplTranslationItemDTO]
    }

    override public func getLanguages() async throws -> [Language] {
        [
            Language(code: "ar", name: "Arabic"),
            Language(code: "bg", name: "Bulgarian"),
            Language(code: "zh", name: "Chinese"),
            Language(code: "cs", name: "Czech"),
            Language(code: "da", name: "Danish"),
            Language(code: "nl", name: "Dutch"),
            Language(code: "en", name: "English"),
            Language(code: "et", name: "Estonian"),
            Language(code: "fi", name: "Finnish"),
            Language(code: "fr", name: "French"),
            Language(code: "de", name: "German"),
            Language(code: "el", name: "Greek"),
            Language(code: "hu", name: "Hungarian"),
            Language(code: "id", name: "Indonesian"),
            Language(code: "it", name: "Italian"),
            Language(code: "ja", name: "Japanese"),
            Language(code: "ko", name: "Korean"),
            Language(code: "lv", name: "Latvian"),
            Language(code: "lt", name: "Lithuanian"),
            Language(code: "nb", name: "Norwegian (Bokmal)"),
            Language(code: "pl", name: "Polish"),
            Language(code: "pt", name: "Portuguese"),
            Language(code: "ro", name: "Romanian"),
            Language(code: "ru", name: "Russian"),
            Language(code: "sk", name: "Slovak"),
            Language(code: "sl", name: "Slovenian"),
            Language(code: "es", name: "Spanish"),
            Language(code: "sv", name: "Swedish"),
            Language(code: "tr", name: "Turkish"),
            Language(code: "uk", name: "Ukrainian")
        ]
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        let url = try buildURL(path: "v1/translate")
        let mappedTarget: String
        switch target.lowercased() {
        case "en": mappedTarget = "en-US"
        case "pt": mappedTarget = "pt-BR"
        case "zh": mappedTarget = "zh-Hans"
        default: mappedTarget = target.lowercased()
        }
        let mappedSource: String? = source.map { src in
            src.lowercased() == "zh" ? "zh-Hans" : src.lowercased()
        }
        let body = DeeplWebRequest(text: [query], targetLang: mappedTarget, sourceLang: mappedSource)
        let headers = [
            "Authorization": "None",
            "Content-Type": "application/json; charset=utf-8"
        ]
        let response = try await http.sendJSONBody(
            DeeplResponseDTO.self,
            url: url,
            method: "POST",
            headers: headers,
            bodyObject: body
        )
        guard let first = response.translations.first else {
            throw TranslationEngineError.emptyTranslation
        }
        return Translation(first.text, detectedLanguage: first.detectedSourceLanguage.lowercased())
    }
}

// MARK: - 5. Kagi Translate Engine (upstream KagiEngine)

public final class KagiEngine: TranslationEngine {
    public override var name: String { "Kagi" }
    public override var defaultUrl: String { "https://translate.kagi.com/" }
    public override var urlModifiable: Bool { false }
    public override var apiKeyState: ApiKeyState { .required }
    public override var supportedModels: [String] {
        [
            "Fastest model",
            "Fastest model with definitions",
            "Best model",
            "Best model with definitions"
        ]
    }

    private struct KagiLanguageDTO: Decodable {
        let language: String
        let name: String
        let supportsFormality: Bool

        enum CodingKeys: String, CodingKey {
            case language, name
            case supportsFormality = "supports_formality"
        }
    }

    private struct KagiMeaningDTO: Decodable {
        let definition: String
        let partOfSpeech: [String]
        let synonyms: [String]
        let dialect: [String]
        let usageNote: String?
        let usageLevel: [String]

        enum CodingKeys: String, CodingKey {
            case definition, synonyms, dialect
            case partOfSpeech = "part_of_speech"
            case usageNote = "usage_note"
            case usageLevel = "usage_level"
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            definition = (try? c.decode(String.self, forKey: .definition)) ?? ""
            partOfSpeech = (try? c.decode([String].self, forKey: .partOfSpeech)) ?? []
            synonyms = (try? c.decode([String].self, forKey: .synonyms)) ?? []
            dialect = (try? c.decode([String].self, forKey: .dialect)) ?? []
            usageNote = try? c.decodeIfPresent(String.self, forKey: .usageNote)
            usageLevel = (try? c.decode([String].self, forKey: .usageLevel)) ?? []
        }
    }

    private struct KagiDefinitionDTO: Decodable {
        let word: String
        let language: String
        let partOfSpeech: [String]
        let usageLevel: [String]
        let primaryMeaning: KagiMeaningDTO?
        let secondaryMeanings: [KagiMeaningDTO]
        let examples: [String]
        let pronunciation: String?
        let etymology: String?
        let usageNotes: [String]
        let imagePrompt: String?

        enum CodingKeys: String, CodingKey {
            case word, language, examples, pronunciation, etymology
            case partOfSpeech = "part_of_speech"
            case usageLevel = "usage_level"
            case primaryMeaning = "primary_meaning"
            case secondaryMeanings = "secondary_meanings"
            case usageNotes = "usage_notes"
            case imagePrompt = "image_prompt"
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            word = (try? c.decode(String.self, forKey: .word)) ?? ""
            language = (try? c.decode(String.self, forKey: .language)) ?? ""
            partOfSpeech = (try? c.decode([String].self, forKey: .partOfSpeech)) ?? []
            usageLevel = (try? c.decode([String].self, forKey: .usageLevel)) ?? []
            primaryMeaning = try? c.decodeIfPresent(KagiMeaningDTO.self, forKey: .primaryMeaning)
            secondaryMeanings = (try? c.decode([KagiMeaningDTO].self, forKey: .secondaryMeanings)) ?? []
            examples = (try? c.decode([String].self, forKey: .examples)) ?? []
            pronunciation = try? c.decodeIfPresent(String.self, forKey: .pronunciation)
            etymology = try? c.decodeIfPresent(String.self, forKey: .etymology)
            usageNotes = (try? c.decode([String].self, forKey: .usageNotes)) ?? []
            imagePrompt = try? c.decodeIfPresent(String.self, forKey: .imagePrompt)
        }
    }

    private struct KagiDetectedLanguageDTO: Decodable {
        let iso: String
        let label: String
    }

    private struct KagiTranslationRequestDTO: Encodable {
        let text: String
        let sourceLang: String
        let targetLang: String
        let skipDefinition: Bool
        let model: String

        enum CodingKeys: String, CodingKey {
            case text, model
            case sourceLang = "source_lang"
            case targetLang = "target_lang"
            case skipDefinition = "skip_definition"
        }
    }

    private struct KagiTranslationResponseDTO: Decodable {
        let translation: String
        let detectedLanguage: KagiDetectedLanguageDTO?
        let definition: KagiDefinitionDTO?

        enum CodingKeys: String, CodingKey {
            case translation, definition
            case detectedLanguage = "detected_language"
        }
    }

    public override func getLanguages() async throws -> [Language] {
        let url = try buildURL(path: "api/list-languages")
        let items = try await http.sendJSON([KagiLanguageDTO].self, url: url)
        return items.map { Language(code: $0.language.lowercased(), name: $0.name) }
    }

    public override func translate(query: String, source: String?, target: String) async throws -> Translation {
        guard let apiKey = configuredApiKey, !apiKey.isEmpty else {
            throw TranslationEngineError.missingApiKey
        }
        let model = effectiveModel
        let fetchDefinitions = model.localizedCaseInsensitiveContains("definitions")
        let useBestModel = model.localizedCaseInsensitiveContains("Best")

        let reqBody = KagiTranslationRequestDTO(
            text: query,
            sourceLang: source ?? "auto",
            targetLang: target,
            skipDefinition: !fetchDefinitions,
            model: useBestModel ? "best" : "standard"
        )
        let url = try buildURL(path: "api/translate")
        let response = try await http.sendJSONBody(
            KagiTranslationResponseDTO.self,
            url: url,
            method: "POST",
            bodyObject: reqBody,
            queryItems: [URLQueryItem(name: "token", value: apiKey)]
        )

        var definitions: [Definition]? = nil
        var similar: [String]? = nil
        var examples: [String]? = nil

        if let def = response.definition {
            var builtDefinitions: [Definition] = []
            if let primary = def.primaryMeaning {
                builtDefinitions.append(Definition(
                    type: primary.partOfSpeech.isEmpty ? nil : primary.partOfSpeech.joined(separator: ", "),
                    definition: primary.definition,
                    example: def.examples.first
                ))
            }
            for secondary in def.secondaryMeanings {
                builtDefinitions.append(Definition(
                    type: secondary.partOfSpeech.isEmpty ? nil : secondary.partOfSpeech.joined(separator: ", "),
                    definition: secondary.definition
                ))
            }
            definitions = builtDefinitions.isEmpty ? nil : builtDefinitions

            var allSynonyms = def.primaryMeaning?.synonyms ?? []
            for secondary in def.secondaryMeanings {
                allSynonyms.append(contentsOf: secondary.synonyms)
            }
            let unique = Array(Set(allSynonyms)).sorted()
            similar = unique.isEmpty ? nil : unique

            examples = def.examples.isEmpty ? nil : def.examples
        }

        return Translation(
            response.translation,
            detectedLanguage: response.detectedLanguage?.iso,
            definitions: definitions,
            similar: similar,
            examples: examples
        )
    }
}
