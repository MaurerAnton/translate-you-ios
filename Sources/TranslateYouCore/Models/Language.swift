// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Represents a translation language with an ISO code and English display name.
public struct Language: Codable, Hashable, Identifiable, Sendable {
    public var id: String { "\(code)_\(name)" }
    public let code: String
    public let name: String

    public init(code: String, name: String) {
        self.code = code
        self.name = name
    }

    public static let auto = Language(code: "", name: "Auto")
    public static let english = Language(code: "en", name: "English")

    public func hash(into hasher: inout Hasher) {
        hasher.combine(code.lowercased())
    }

    /// Matches upstream `DbLanguage.equals` semantics: code or name case-insensitively equal.
    public static func == (lhs: Language, rhs: Language) -> Bool {
        lhs.code.caseInsensitiveCompare(rhs.code) == .orderedSame ||
            lhs.name.caseInsensitiveCompare(rhs.name) == .orderedSame
    }
}

/// Comprehensive English-only ISO-639 language catalog used for locale code resolution.
public enum LanguageCatalog {
    /// Sorted canonical catalog of ~165 ISO-639 languages with strict English display names.
    public static let allLanguages: [Language] = [
        Language(code: "af", name: "Afrikaans"),
        Language(code: "sq", name: "Albanian"),
        Language(code: "am", name: "Amharic"),
        Language(code: "ar", name: "Arabic"),
        Language(code: "hy", name: "Armenian"),
        Language(code: "as", name: "Assamese"),
        Language(code: "ay", name: "Aymara"),
        Language(code: "az", name: "Azerbaijani"),
        Language(code: "bm", name: "Bambara"),
        Language(code: "eu", name: "Basque"),
        Language(code: "be", name: "Belarusian"),
        Language(code: "bn", name: "Bengali"),
        Language(code: "bho", name: "Bhojpuri"),
        Language(code: "bs", name: "Bosnian"),
        Language(code: "bg", name: "Bulgarian"),
        Language(code: "ca", name: "Catalan"),
        Language(code: "ceb", name: "Cebuano"),
        Language(code: "zh", name: "Chinese (Simplified)"),
        Language(code: "zh-CN", name: "Chinese (Simplified)"),
        Language(code: "zh-TW", name: "Chinese (Traditional)"),
        Language(code: "zh-Hans", name: "Chinese (Simplified)"),
        Language(code: "zh-Hant", name: "Chinese (Traditional)"),
        Language(code: "zh-HK", name: "Chinese (Cantonese)"),
        Language(code: "co", name: "Corsican"),
        Language(code: "hr", name: "Croatian"),
        Language(code: "cs", name: "Czech"),
        Language(code: "da", name: "Danish"),
        Language(code: "dv", name: "Dhivehi"),
        Language(code: "doi", name: "Dogri"),
        Language(code: "nl", name: "Dutch"),
        Language(code: "en", name: "English"),
        Language(code: "eo", name: "Esperanto"),
        Language(code: "et", name: "Estonian"),
        Language(code: "ee", name: "Ewe"),
        Language(code: "tl", name: "Filipino"),
        Language(code: "fil", name: "Filipino"),
        Language(code: "fi", name: "Finnish"),
        Language(code: "fr", name: "French"),
        Language(code: "fy", name: "Frisian"),
        Language(code: "gl", name: "Galician"),
        Language(code: "ka", name: "Georgian"),
        Language(code: "de", name: "German"),
        Language(code: "el", name: "Greek"),
        Language(code: "gn", name: "Guarani"),
        Language(code: "gu", name: "Gujarati"),
        Language(code: "ht", name: "Haitian Creole"),
        Language(code: "ha", name: "Hausa"),
        Language(code: "haw", name: "Hawaiian"),
        Language(code: "he", name: "Hebrew"),
        Language(code: "iw", name: "Hebrew"),
        Language(code: "hi", name: "Hindi"),
        Language(code: "hmn", name: "Hmong"),
        Language(code: "hu", name: "Hungarian"),
        Language(code: "is", name: "Icelandic"),
        Language(code: "ig", name: "Igbo"),
        Language(code: "ilo", name: "Ilocano"),
        Language(code: "id", name: "Indonesian"),
        Language(code: "ga", name: "Irish"),
        Language(code: "it", name: "Italian"),
        Language(code: "ja", name: "Japanese"),
        Language(code: "jv", name: "Javanese"),
        Language(code: "kn", name: "Kannada"),
        Language(code: "kk", name: "Kazakh"),
        Language(code: "km", name: "Khmer"),
        Language(code: "rw", name: "Kinyarwanda"),
        Language(code: "gom", name: "Konkani"),
        Language(code: "ko", name: "Korean"),
        Language(code: "kri", name: "Krio"),
        Language(code: "ku", name: "Kurdish (Kurmanji)"),
        Language(code: "ckb", name: "Kurdish (Sorani)"),
        Language(code: "ky", name: "Kyrgyz"),
        Language(code: "lo", name: "Lao"),
        Language(code: "la", name: "Latin"),
        Language(code: "lv", name: "Latvian"),
        Language(code: "ln", name: "Lingala"),
        Language(code: "lt", name: "Lithuanian"),
        Language(code: "lg", name: "Luganda"),
        Language(code: "lb", name: "Luxembourgish"),
        Language(code: "mk", name: "Macedonian"),
        Language(code: "mai", name: "Maithili"),
        Language(code: "mg", name: "Malagasy"),
        Language(code: "ms", name: "Malay"),
        Language(code: "ml", name: "Malayalam"),
        Language(code: "mt", name: "Maltese"),
        Language(code: "mi", name: "Maori"),
        Language(code: "mr", name: "Marathi"),
        Language(code: "mni-Mtei", name: "Meiteilon (Manipuri)"),
        Language(code: "lus", name: "Mizo"),
        Language(code: "mn", name: "Mongolian"),
        Language(code: "my", name: "Myanmar (Burmese)"),
        Language(code: "ne", name: "Nepali"),
        Language(code: "no", name: "Norwegian"),
        Language(code: "nb", name: "Norwegian (Bokmal)"),
        Language(code: "nn", name: "Norwegian (Nynorsk)"),
        Language(code: "ny", name: "Nyanja (Chichewa)"),
        Language(code: "or", name: "Odia (Oriya)"),
        Language(code: "om", name: "Oromo"),
        Language(code: "ps", name: "Pashto"),
        Language(code: "fa", name: "Persian"),
        Language(code: "pl", name: "Polish"),
        Language(code: "pt", name: "Portuguese"),
        Language(code: "pt-BR", name: "Portuguese (Brazil)"),
        Language(code: "pa", name: "Punjabi"),
        Language(code: "qu", name: "Quechua"),
        Language(code: "ro", name: "Romanian"),
        Language(code: "ru", name: "Russian"),
        Language(code: "sm", name: "Samoan"),
        Language(code: "sa", name: "Sanskrit"),
        Language(code: "gd", name: "Scots Gaelic"),
        Language(code: "nso", name: "Sepedi"),
        Language(code: "sr", name: "Serbian"),
        Language(code: "st", name: "Sesotho"),
        Language(code: "sn", name: "Shona"),
        Language(code: "sd", name: "Sindhi"),
        Language(code: "si", name: "Sinhala"),
        Language(code: "sk", name: "Slovak"),
        Language(code: "sl", name: "Slovenian"),
        Language(code: "so", name: "Somali"),
        Language(code: "es", name: "Spanish"),
        Language(code: "su", name: "Sundanese"),
        Language(code: "sw", name: "Swahili"),
        Language(code: "sv", name: "Swedish"),
        Language(code: "tg", name: "Tajik"),
        Language(code: "ta", name: "Tamil"),
        Language(code: "tt", name: "Tatar"),
        Language(code: "te", name: "Telugu"),
        Language(code: "th", name: "Thai"),
        Language(code: "ti", name: "Tigrinya"),
        Language(code: "ts", name: "Tsonga"),
        Language(code: "tr", name: "Turkish"),
        Language(code: "tk", name: "Turkmen"),
        Language(code: "ak", name: "Twi"),
        Language(code: "uk", name: "Ukrainian"),
        Language(code: "ur", name: "Urdu"),
        Language(code: "ug", name: "Uyghur"),
        Language(code: "uz", name: "Uzbek"),
        Language(code: "vi", name: "Vietnamese"),
        Language(code: "cy", name: "Welsh"),
        Language(code: "xh", name: "Xhosa"),
        Language(code: "yi", name: "Yiddish"),
        Language(code: "yo", name: "Yoruba"),
        Language(code: "zu", name: "Zulu"),
        Language(code: "kab", name: "Kabyle"),
        Language(code: "ia", name: "Interlingua"),
        Language(code: "sc", name: "Sardinian"),
        Language(code: "sat", name: "Santali"),
        Language(code: "oc", name: "Occitan"),
        Language(code: "br", name: "Breton"),
        Language(code: "fo", name: "Faroese"),
        Language(code: "fy-NL", name: "Western Frisian"),
        Language(code: "yue", name: "Cantonese"),
        Language(code: "ast", name: "Asturian"),
        Language(code: "ba", name: "Bashkir"),
        Language(code: "ceb-x", name: "Cebuano"),
        Language(code: "cv", name: "Chuvash"),
        Language(code: "sjn", name: "Elvish (Sindarin)"),
        Language(code: "emj", name: "Emoji"),
        Language(code: "mrj", name: "Hill Mari"),
        Language(code: "kazlat", name: "Kazakh (Latin)"),
        Language(code: "kv", name: "Komi"),
        Language(code: "mhr", name: "Mari"),
        Language(code: "os", name: "Ossetian"),
        Language(code: "pap", name: "Papiamento"),
        Language(code: "sr-Latn", name: "Serbian (Latin)"),
        Language(code: "tyv", name: "Tuvan"),
        Language(code: "udm", name: "Udmurt"),
        Language(code: "uzbcyr", name: "Uzbek (Cyrillic)"),
        Language(code: "sah", name: "Yakut")
    ]

    private static let nameByNormalizedCode: [String: String] = {
        var map: [String: String] = [:]
        for lang in allLanguages {
            let key = normalize(lang.code)
            if map[key] == nil {
                map[key] = lang.name
            }
        }
        return map
    }()

    private static let nameByLowercasedExact: [String: String] = {
        var map: [String: String] = [:]
        for lang in allLanguages {
            let key = lang.code.lowercased()
            if map[key] == nil {
                map[key] = lang.name
            }
        }
        return map
    }()

    public static func normalize(_ code: String) -> String {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let replaced = trimmed.replacingOccurrences(of: "_", with: "-")
        return replaced.split(separator: "-").first.map(String.init)?.lowercased() ?? replaced.lowercased()
    }

    /// Resolves any ISO code (two-letter, BCP-47, or three-letter) to an English display name.
    public static func englishName(for code: String) -> String {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Auto" }
        if let exact = nameByLowercasedExact[trimmed.lowercased()] {
            return exact
        }
        let norm = normalize(trimmed)
        if let found = nameByNormalizedCode[norm] {
            return found
        }
        if let iso2 = iso2FromIso3[norm], let found = nameByNormalizedCode[iso2] {
            return found
        }
        return trimmed
    }

    /// Maps ISO 639-1 two-letter code -> ISO 639-2/3 three-letter code (used by Apertium).
    public static let iso2ToIso3: [String: String] = [
        "aa": "aar", "ab": "abk", "ae": "ave", "af": "afr", "ak": "aka",
        "am": "amh", "an": "arg", "ar": "ara", "as": "asm", "av": "ava",
        "ay": "aym", "az": "aze", "ba": "bak", "be": "bel", "bg": "bul",
        "bh": "bih", "bi": "bis", "bm": "bam", "bn": "ben", "bo": "bod",
        "br": "bre", "bs": "bos", "ca": "cat", "ce": "che", "ch": "cha",
        "co": "cos", "cr": "cre", "cs": "ces", "cu": "chu", "cv": "chv",
        "cy": "cym", "da": "dan", "de": "deu", "dv": "div", "dz": "dzo",
        "ee": "ewe", "el": "ell", "en": "eng", "eo": "epo", "es": "spa",
        "et": "est", "eu": "eus", "fa": "fas", "ff": "ful", "fi": "fin",
        "fj": "fij", "fo": "fao", "fr": "fra", "fy": "fry", "ga": "gle",
        "gd": "gla", "gl": "glg", "gn": "grn", "gu": "guj", "gv": "glv",
        "ha": "hau", "he": "heb", "hi": "hin", "ho": "hmo", "hr": "hrv",
        "ht": "hat", "hu": "hun", "hy": "hye", "hz": "her", "ia": "ina",
        "id": "ind", "ie": "ile", "ig": "ibo", "ii": "iii", "ik": "ipk",
        "io": "ido", "is": "isl", "it": "ita", "iu": "iku", "ja": "jpn",
        "jv": "jav", "ka": "kat", "kg": "kon", "ki": "kik", "kj": "kua",
        "kk": "kaz", "kl": "kal", "km": "khm", "kn": "kan", "ko": "kor",
        "kr": "kau", "ks": "kas", "ku": "kur", "kv": "kom", "kw": "cor",
        "ky": "kir", "la": "lat", "lb": "ltz", "lg": "lug", "li": "lim",
        "ln": "lin", "lo": "lao", "lt": "lit", "lu": "lub", "lv": "lav",
        "mg": "mlg", "mh": "mah", "mi": "mri", "mk": "mkd", "ml": "mal",
        "mn": "mon", "mr": "mar", "ms": "msa", "mt": "mlt", "my": "mya",
        "na": "nau", "nb": "nob", "nd": "nde", "ne": "nep", "ng": "ndo",
        "nl": "nld", "nn": "nno", "no": "nor", "nr": "nbl", "nv": "nav",
        "ny": "nya", "oc": "oci", "oj": "oji", "om": "orm", "or": "ori",
        "os": "oss", "pa": "pan", "pi": "pli", "pl": "pol", "ps": "pus",
        "pt": "por", "qu": "que", "rm": "roh", "rn": "run", "ro": "ron",
        "ru": "rus", "rw": "kin", "sa": "san", "sc": "srd", "sd": "snd",
        "se": "sme", "sg": "sag", "si": "sin", "sk": "slk", "sl": "slv",
        "sm": "smo", "sn": "sna", "so": "som", "sq": "sqi", "sr": "srp",
        "ss": "ssw", "st": "sot", "su": "sun", "sv": "swe", "sw": "swa",
        "ta": "tam", "te": "tel", "tg": "tgk", "th": "tha", "ti": "tir",
        "tk": "tuk", "tl": "tgl", "tn": "tsn", "to": "ton", "tr": "tur",
        "ts": "tso", "tt": "tat", "tw": "twi", "ty": "tah", "ug": "uig",
        "uk": "ukr", "ur": "urd", "uz": "uzb", "ve": "ven", "vi": "vie",
        "vo": "vol", "wa": "wln", "wo": "wol", "xh": "xho", "yi": "yid",
        "yo": "yor", "za": "zha", "zh": "zho", "zu": "zul",
        "ast": "ast", "arg": "arg", "oc": "oci", "srd": "srd", "nds": "nds"
    ]

    public static let iso3ToIso2: [String: String] = {
        var map: [String: String] = [:]
        // Handle legacy ISO 639-2/B and /T aliases that Apertium uses
        let aliases: [(String, String)] = [
            ("bul", "bg"), ("cat", "ca"), ("ces", "cs"), ("dan", "da"),
            ("deu", "de"), ("ger", "de"), ("ell", "el"), ("gre", "el"),
            ("eng", "en"), ("spa", "es"), ("eus", "eu"), ("baq", "eu"),
            ("est", "et"), ("fin", "fi"), ("fra", "fr"), ("fre", "fr"),
            ("glg", "gl"), ("hrv", "hr"), ("hun", "hu"), ("ind", "id"),
            ("isl", "is"), ("ice", "is"), ("ita", "it"), ("kat", "ka"),
            ("geo", "ka"), ("ltz", "lb"), ("mkd", "mk"), ("mac", "mk"),
            ("nld", "nl"), ("dut", "nl"), ("nor", "no"), ("nob", "nb"),
            ("nno", "nn"), ("pol", "pl"), ("por", "pt"), ("ron", "ro"),
            ("rum", "ro"), ("srd", "sc"), ("slk", "sk"), ("slo", "sk"),
            ("slv", "sl"), ("sqi", "sq"), ("alb", "sq"), ("srp", "sr"),
            ("swe", "sv"), ("ukr", "uk"), ("zho", "zh"), ("chi", "zh")
        ]
        for (iso2, iso3) in iso2ToIso3 {
            map[iso3] = iso2
        }
        for (iso3, iso2) in aliases {
            map[iso3] = iso2
        }
        return map
    }()

    /// Languages sorted alphabetically for UI display.
    public static func sortedUnique() -> [Language] {
        var seen = Set<String>()
        var result: [Language] = []
        for lang in allLanguages {
            let key = lang.code.lowercased()
            if seen.insert(key).inserted {
                result.append(lang)
            }
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
