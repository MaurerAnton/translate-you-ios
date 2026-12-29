// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Theme modes matching upstream `ThemeMode` enum.
public enum ThemeMode: Int, Codable, CaseIterable, Identifiable, Sendable {
    case auto = 0
    case light = 1
    case dark = 2
    case black = 3

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .auto: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        case .black: return "Black"
        }
    }
}

/// Upstream about links matching `AboutLinks.kt`.
public enum AboutLinks {
    public static let privacyPolicy = "https://raw.githubusercontent.com/you-apps/TranslateYou/master/PRIVACY%20POLICY.md"
    public static let author = "https://you-apps.github.io"
    public static let github = "https://github.com/you-apps/TranslateYou"
    public static let portGitHub = "https://github.com/MaurerAnton/translate-you-ios"
    public static let gnu = "https://www.gnu.org/licenses/gpl-3.0.en.html"
    public static let tessRepo = "https://github.com/tesseract-ocr/tessdata_fast"
}

/// Default accent color matching upstream `Theme.kt` (`defaultAccentColor = "0088aa"`).
public let defaultAccentHex = "0088aa"

/// Theme accents palette offered in the Accent Color picker.
public struct AccentPreset: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let hex: String

    public init(name: String, hex: String) {
        self.id = hex
        self.name = name
        self.hex = hex
    }

    public static let presets: [AccentPreset] = [
        AccentPreset(name: "Teal", hex: "0088aa"),
        AccentPreset(name: "Blue", hex: "2563eb"),
        AccentPreset(name: "Indigo", hex: "4f46e5"),
        AccentPreset(name: "Violet", hex: "7c3aed"),
        AccentPreset(name: "Pink", hex: "db2777"),
        AccentPreset(name: "Red", hex: "dc2626"),
        AccentPreset(name: "Orange", hex: "ea580c"),
        AccentPreset(name: "Green", hex: "16a34a"),
        AccentPreset(name: "Lime", hex: "65a30d")
    ]
}

/// Embedded privacy policy text corresponding to upstream `PRIVACY POLICY.md`.
public enum PrivacyPolicyText {
    public static let content = """
    Privacy Policy for Translate You

    Introduction
    This privacy policy covers the use of the Translate You application.

    Translate You was built as a free and open source application. It is provided free of charge and is intended for use as is.

    Data We Collect
    Translate You does not collect any statistics, personal information, or analytics from its users. Translate You does not contain any advertising SDK or user/device tracker.

    History
    Translate You can, at the explicit request of the user, keep a history and favorites of translations retrieved from different translation services. This data is stored locally on your device without ever being shared, whether with a third-party service or with developers.

    Credentials
    API keys and custom instance URLs are stored locally on your device only upon the user's explicit request.

    Third-Party Translation APIs
    Depending on the translation engine selected by the user, requests are sent directly from your device to that engine's server (e.g., LibreTranslate, Lingva, SimplyTranslate, Mozhi, Wikimedia MinT, Apertium, OneRing, DeepL, MyMemory, Yandex, PONS, Glosbe, LaraTranslate, Kagi Translate, Iciba, Bing, Papago, or any self-hosted instance URL configured by the user).

    Permissions
    - Network access: required to contact the selected translation engine.
    - Camera / Photos: used only at your request for on-device optical character recognition.
    - Microphone / Speech Recognition: used only at your request for speech-to-text input.
    """
}

/// Supported application UI languages matching upstream `LocaleHelper.getLanguages`.
public struct AppLanguageOption: Identifiable, Hashable, Sendable {
    public let code: String
    public let name: String
    public var id: String { code }

    public init(code: String, name: String) {
        self.code = code
        self.name = name
    }
}

public enum AppLanguageCatalog {
    public static let options: [AppLanguageOption] = [
        AppLanguageOption(code: "", name: "System"),
        AppLanguageOption(code: "en", name: "English"),
        AppLanguageOption(code: "ar", name: "Arabic"),
        AppLanguageOption(code: "az", name: "Azerbaijani"),
        AppLanguageOption(code: "be", name: "Belarusian"),
        AppLanguageOption(code: "bg", name: "Bulgarian"),
        AppLanguageOption(code: "bn", name: "Bengali"),
        AppLanguageOption(code: "ca", name: "Catalan"),
        AppLanguageOption(code: "cs", name: "Czech"),
        AppLanguageOption(code: "da", name: "Danish"),
        AppLanguageOption(code: "de", name: "German"),
        AppLanguageOption(code: "es", name: "Spanish"),
        AppLanguageOption(code: "et", name: "Estonian"),
        AppLanguageOption(code: "fa", name: "Persian"),
        AppLanguageOption(code: "fi", name: "Finnish"),
        AppLanguageOption(code: "fil", name: "Filipino"),
        AppLanguageOption(code: "fr-FR", name: "French"),
        AppLanguageOption(code: "he", name: "Hebrew"),
        AppLanguageOption(code: "hi", name: "Hindi"),
        AppLanguageOption(code: "hu", name: "Hungarian"),
        AppLanguageOption(code: "ia", name: "Interlingua"),
        AppLanguageOption(code: "id", name: "Indonesian"),
        AppLanguageOption(code: "it", name: "Italian"),
        AppLanguageOption(code: "ja", name: "Japanese"),
        AppLanguageOption(code: "kab", name: "Kabyle"),
        AppLanguageOption(code: "ko", name: "Korean"),
        AppLanguageOption(code: "lt", name: "Lithuanian"),
        AppLanguageOption(code: "ml", name: "Malayalam"),
        AppLanguageOption(code: "ms", name: "Malay"),
        AppLanguageOption(code: "nb-NO", name: "Norwegian Bokmal"),
        AppLanguageOption(code: "nl", name: "Dutch"),
        AppLanguageOption(code: "nn", name: "Norwegian Nynorsk"),
        AppLanguageOption(code: "or", name: "Odia"),
        AppLanguageOption(code: "pa", name: "Punjabi"),
        AppLanguageOption(code: "pa-PK", name: "Punjabi (Pakistan)"),
        AppLanguageOption(code: "pl", name: "Polish"),
        AppLanguageOption(code: "pt", name: "Portuguese"),
        AppLanguageOption(code: "pt-BR", name: "Portuguese (Brazil)"),
        AppLanguageOption(code: "ro", name: "Romanian"),
        AppLanguageOption(code: "ru", name: "Russian"),
        AppLanguageOption(code: "sat", name: "Santali"),
        AppLanguageOption(code: "sc", name: "Sardinian"),
        AppLanguageOption(code: "sr", name: "Serbian"),
        AppLanguageOption(code: "sv", name: "Swedish"),
        AppLanguageOption(code: "ta", name: "Tamil"),
        AppLanguageOption(code: "tr", name: "Turkish"),
        AppLanguageOption(code: "tt", name: "Tatar"),
        AppLanguageOption(code: "uk", name: "Ukrainian"),
        AppLanguageOption(code: "vi", name: "Vietnamese"),
        AppLanguageOption(code: "zh-CN", name: "Chinese (Simplified)"),
        AppLanguageOption(code: "zh-TW", name: "Chinese (Traditional)")
    ]
}
