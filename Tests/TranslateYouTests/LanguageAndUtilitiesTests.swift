// SPDX-License-Identifier: GPL-3.0-only

import XCTest
@testable import TranslateYouCore

final class LanguageAndUtilitiesTests: XCTestCase {
    func testLanguageCatalogEnglishResolutionAndNormalization() {
        XCTAssertEqual(LanguageCatalog.normalize("en-US"), "en")
        XCTAssertEqual(LanguageCatalog.normalize("pt_BR"), "pt")
        XCTAssertEqual(LanguageCatalog.englishName(for: "en"), "English")
        XCTAssertEqual(LanguageCatalog.englishName(for: "de"), "German")
        XCTAssertEqual(LanguageCatalog.englishName(for: "ja-JP"), "Japanese")
        XCTAssertEqual(LanguageCatalog.englishName(for: "zh-CN"), "Chinese (Simplified)")
        XCTAssertEqual(LanguageCatalog.englishName(for: "ger"), "German")
        XCTAssertEqual(LanguageCatalog.englishName(for: "fre"), "French")
        XCTAssertEqual(LanguageCatalog.englishName(for: "eng"), "English")
        XCTAssertEqual(LanguageCatalog.englishName(for: ""), "Auto")
        XCTAssertEqual(LanguageCatalog.englishName(for: "xyz-unknown"), "xyz-unknown")
    }

    func testLanguageCatalogIsoConversionAndSortedUnique() {
        XCTAssertEqual(LanguageCatalog.iso2ToIso3["en"], "eng")
        XCTAssertEqual(LanguageCatalog.iso2ToIso3["de"], "deu")
        XCTAssertEqual(LanguageCatalog.iso3ToIso2["eng"], "en")
        XCTAssertEqual(LanguageCatalog.iso3ToIso2["spa"], "es")
        XCTAssertEqual(LanguageCatalog.iso3ToIso2["ger"], "de")
        XCTAssertEqual(LanguageCatalog.iso3ToIso2["fre"], "fr")

        let sorted = LanguageCatalog.sortedUnique()
        XCTAssertGreaterThanOrEqual(sorted.count, 150)
        for i in 1..<sorted.count {
            XCTAssertLessThanOrEqual(
                sorted[i - 1].name.localizedCaseInsensitiveCompare(sorted[i].name),
                .orderedSame
            )
        }
    }

    func testLanguageEqualityCaseInsensitive() {
        let a = Language(code: "en", name: "English")
        let b = Language(code: "EN", name: "english")
        XCTAssertEqual(a, b)
    }

    func testTextFormattingUtilities() {
        XCTAssertEqual(TextFormatting.capitalizeFirst("hello"), "Hello")
        XCTAssertEqual(TextFormatting.capitalizeFirst("World"), "World")
        XCTAssertEqual(TextFormatting.capitalizeFirst(""), "")

        XCTAssertEqual(TextFormatting.formatBytes(512), "512 B")
        XCTAssertEqual(TextFormatting.formatBytes(2048), "2.00 KB")
        XCTAssertEqual(TextFormatting.formatBytes(5 * 1024 * 1024), "5.00 MB")
        XCTAssertEqual(TextFormatting.formatBytes(2 * 1024 * 1024 * 1024), "2.00 GB")

        let dirty = "<b>Hello</b> &amp; welcome<br/>Next line"
        XCTAssertEqual(TextFormatting.cleanHTML(dirty), "Hello & welcome\nNext line")

        let paragraphs = TextFormatting.paragraphs("Line one\n\n  Line two  \n")
        XCTAssertEqual(paragraphs, ["Line one", "Line two"])
    }

    func testShareInputParsing() {
        let url = URL(string: "translate://translate?text=Hello%20world&source=en&target=de")!
        let parsed = TextFormatting.parseSharedInput(url: url)
        XCTAssertEqual(parsed?.text, "Hello world")
        XCTAssertEqual(parsed?.source, "en")
        XCTAssertEqual(parsed?.target, "de")

        let plain = TextFormatting.parseSharedInput(url: nil, sharedText: "Sample text")
        XCTAssertEqual(plain?.text, "Sample text")
        XCTAssertNil(plain?.source)
        XCTAssertNil(plain?.target)

        XCTAssertNil(TextFormatting.parseSharedInput(url: nil, sharedText: "   "))
    }

    func testDefinitionAndTranslationAdditionalInfo() {
        let def = Definition(type: "noun", definition: "a greeting", example: "say hello", synonym: "hi")
        XCTAssertEqual(def.formattedText, "noun • a greeting • say hello • hi")

        let emptyTrans = Translation("Hello")
        XCTAssertFalse(emptyTrans.hasAdditionalInfo)

        let richTrans = Translation("Hallo", detectedLanguage: "en", transliterations: ["ha-lo"], definitions: [def], similar: ["Moin"], examples: ["Hi!"], alternativeTranslations: ["Servus"])
        XCTAssertTrue(richTrans.hasAdditionalInfo)
    }

    func testEngineCapabilitiesAndMultiSelectState() {
        let prefs = PreferencesStore.makeEphemeral()
        let engines = EngineRegistry.makeAllEngines(settingsProvider: prefs)
        let summaries = engines.map(EngineCapabilitySummary.init)

        let mozhi = summaries.first { $0.name == "Mozhi" }!
        XCTAssertEqual(mozhi.category, .openSource)
        XCTAssertTrue(mozhi.supportsCustomInstance)
        XCTAssertTrue(mozhi.supportsAudio)
        XCTAssertTrue(mozhi.supportsModels)

        let deepl = summaries.first { $0.name == "DeepL (Authenticated, free API)" }!
        XCTAssertEqual(deepl.category, .proprietary)
        XCTAssertTrue(deepl.requiresApiKey)

        var state = MultiSelectEngineState(selectedNames: ["Mozhi", "Invalid"], availableEngines: ["Mozhi", "LibreTranslate", "Lingva"])
        XCTAssertEqual(state.selectedNames, ["Mozhi"])
        state.toggle("LibreTranslate")
        XCTAssertEqual(state.selectedNames, ["Mozhi", "LibreTranslate"])
        state.toggle("Mozhi")
        XCTAssertEqual(state.selectedNames, ["LibreTranslate"])
        state.selectAll()
        XCTAssertEqual(state.selectedNames.count, 3)
        state.clearAll()
        XCTAssertTrue(state.selectedNames.isEmpty)
    }

    func testSpeechServiceAudioLRUEviction() {
        let service = SpeechService()
        XCTAssertEqual(SpeechService.maxAudioCacheSize, 10)
        for i in 0..<12 {
            service.storeAudio(Data([UInt8(i)]), for: "key-\(i)")
        }
        XCTAssertEqual(service.cacheCount(), 10)
        XCTAssertNil(service.cachedAudio(for: "key-0"))
        XCTAssertNil(service.cachedAudio(for: "key-1"))
        XCTAssertNotNil(service.cachedAudio(for: "key-2"))
        XCTAssertNotNil(service.cachedAudio(for: "key-11"))
        service.stopPlayback()
    }

    func testAppLanguageCatalogAndPrivacyPolicy() {
        XCTAssertGreaterThanOrEqual(AppLanguageCatalog.options.count, 50)
        XCTAssertEqual(AppLanguageCatalog.options.first?.code, "")
        XCTAssertEqual(AppLanguageCatalog.options.first?.name, "System")
        XCTAssertTrue(PrivacyPolicyText.content.contains("Privacy Policy"))
        XCTAssertEqual(AboutLinks.github, "https://github.com/you-apps/TranslateYou")
        XCTAssertEqual(defaultAccentHex, "0088aa")
    }
}
