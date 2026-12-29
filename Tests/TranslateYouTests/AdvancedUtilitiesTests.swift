// SPDX-License-Identifier: GPL-3.0-only

import XCTest
@testable import TranslateYouCore

final class AdvancedUtilitiesTests: XCTestCase {
    private var prefs: PreferencesStore!
    private var transport: EngineTransport!

    override func setUp() {
        super.setUp()
        prefs = PreferencesStore.makeEphemeral()
        transport = MockURLProtocol.makeTransport()
        MockURLProtocol.requestHandler = nil
    }

    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        super.tearDown()
    }

    func testLocalLanguageDetectorScriptsAndRankedCandidates() {
        XCTAssertEqual(LocalLanguageDetector.detectLanguageCode(for: "Hello, how are you doing today?"), "en")
        XCTAssertEqual(LocalLanguageDetector.detectLanguageCode(for: "Bonjour tout le monde"), "fr")
        XCTAssertEqual(LocalLanguageDetector.detectLanguageCode(for: "こんにちは世界"), "ja")
        XCTAssertEqual(LocalLanguageDetector.detectLanguageCode(for: "안녕하세요 반갑습니다"), "ko")
        XCTAssertEqual(LocalLanguageDetector.detectLanguageCode(for: "مرحبا كيف حالك"), "ar")
        XCTAssertNil(LocalLanguageDetector.detectLanguageCode(for: "a"))

        let candidates = LocalLanguageDetector.rankedCandidates(for: "This is a clear English sentence for testing.", limit: 3)
        XCTAssertFalse(candidates.isEmpty)
        XCTAssertEqual(candidates.first?.code, "en")

        let resolved = LocalLanguageDetector.resolveSourceForStrictEngine(
            query: "Hello world",
            selectedSource: .auto
        )
        XCTAssertEqual(resolved?.code, "en")

        let explicit = LocalLanguageDetector.resolveSourceForStrictEngine(
            query: "Hello world",
            selectedSource: Language(code: "de", name: "German")
        )
        XCTAssertEqual(explicit?.code, "de")
    }

    func testCustomInstanceValidatorAndPresets() {
        let valid = CustomInstanceValidator.validate("https://libretranslate.example.com/api")
        XCTAssertTrue(valid.isValid)
        XCTAssertEqual(valid.normalizedURL, "https://libretranslate.example.com/api/")
        XCTAssertFalse(valid.isLoopback)
        XCTAssertFalse(valid.isPrivateNetwork)
        XCTAssertEqual(valid.scheme, "https")

        let loopback = CustomInstanceValidator.validate("http://localhost:5000")
        XCTAssertTrue(loopback.isValid)
        XCTAssertTrue(loopback.isLoopback)
        XCTAssertTrue(loopback.isPrivateNetwork)
        XCTAssertEqual(loopback.port, 5000)

        let lan = CustomInstanceValidator.validate("http://192.168.1.42:8080/translate")
        XCTAssertTrue(lan.isValid)
        XCTAssertTrue(lan.isPrivateNetwork)

        let priv172 = CustomInstanceValidator.validate("http://172.20.0.5:3000")
        XCTAssertTrue(priv172.isPrivateNetwork)

        let invalidScheme = CustomInstanceValidator.validate("ftp://bad.example.com")
        XCTAssertFalse(invalidScheme.isValid)

        let empty = CustomInstanceValidator.validate("   ")
        XCTAssertFalse(empty.isValid)

        XCTAssertTrue(EngineInstancePresetCatalog.hasPresets(for: "LibreTranslate"))
        XCTAssertTrue(EngineInstancePresetCatalog.presets(for: "Mozhi").count >= 2)
        XCTAssertFalse(EngineInstancePresetCatalog.hasPresets(for: "Bing"))
    }

    func testTranslationCacheLRUAndTTLAndEngineInvalidation() {
        let cache = TranslationCache(capacity: 3, ttl: 60)
        let t0 = Date(timeIntervalSince1970: 1000)

        let k1 = TranslationCacheKey(engineName: "Mozhi", endpointURL: "https://a/", source: "en", target: "de", query: "one")
        let k2 = TranslationCacheKey(engineName: "Mozhi", endpointURL: "https://a/", source: "en", target: "de", query: "two")
        let k3 = TranslationCacheKey(engineName: "Lingva", endpointURL: "https://b/", source: "en", target: "de", query: "three")
        let k4 = TranslationCacheKey(engineName: "LibreTranslate", endpointURL: "https://c/", source: "en", target: "de", query: "four")

        cache.store(Translation("eins"), for: k1, now: t0)
        cache.store(Translation("zwei"), for: k2, now: t0)
        cache.store(Translation("drei"), for: k3, now: t0)

        // Access k1 to refresh LRU position so k2 is evicted on next insert
        XCTAssertEqual(cache.value(for: k1, now: t0.addingTimeInterval(5))?.translatedText, "eins")
        cache.store(Translation("vier"), for: k4, now: t0.addingTimeInterval(10))

        XCTAssertEqual(cache.count, 3)
        XCTAssertNil(cache.value(for: k2, now: t0.addingTimeInterval(11)))
        XCTAssertNotNil(cache.value(for: k1, now: t0.addingTimeInterval(11)))

        // TTL expiration
        XCTAssertNil(cache.value(for: k3, now: t0.addingTimeInterval(100)))

        // Invalidate engine
        cache.invalidateEngine("Mozhi")
        XCTAssertNil(cache.value(for: k1, now: t0.addingTimeInterval(12)))
        XCTAssertNotNil(cache.value(for: k4, now: t0.addingTimeInterval(12)))

        let stats = cache.statistics
        XCTAssertGreaterThan(stats.hits, 0)
        XCTAssertGreaterThan(stats.misses, 0)
    }

    func testEngineRouterFallbackAndCaching() async throws {
        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.status(500, body: "overload", url: req.url!)
        }
        let brokenPrimary = LibreTranslateEngine(settingsProvider: prefs, transport: transport)
        let workingBackup = MockTranslationEngine(name: "Mozhi", settingsProvider: prefs, replyPrefix: "Fallback")
        let secondBackup = MockTranslationEngine(name: "Lingva", settingsProvider: prefs, replyPrefix: "Secondary")

        let router = EngineRouter(cache: TranslationCache(capacity: 16))
        let result = try await router.translateWithFallback(
            query: "Hello",
            source: "en",
            target: "de",
            primary: brokenPrimary,
            backupEngines: [workingBackup, secondBackup]
        )
        XCTAssertEqual(result.winningEngineName, "Mozhi")
        XCTAssertTrue(result.translation.translatedText.contains("Fallback"))
        XCTAssertNotNil(result.failedEngines["LibreTranslate"])
        XCTAssertEqual(result.attemptedEngineNames, ["LibreTranslate", "Mozhi"])

        // Second call should hit cache for Mozhi without calling network again
        let cachedResult = try await router.translateWithFallback(
            query: "Hello",
            source: "en",
            target: "de",
            primary: brokenPrimary,
            backupEngines: [workingBackup]
        )
        XCTAssertEqual(cachedResult.winningEngineName, "Mozhi")

        // Glossary lookup
        let glossaryHit = router.translateUsingLocalGlossary(query: "Hello", entries: ["hello": "Hallo"])
        XCTAssertEqual(glossaryHit?.translatedText, "Hallo")
        XCTAssertNil(router.translateUsingLocalGlossary(query: "Missing", entries: ["hello": "Hallo"]))
    }

    func testDictionaryBreakdownAndPhrasebookExporters() throws {
        let translation = Translation(
            "Hallo",
            detectedLanguage: "en",
            transliterations: ["ha-lo"],
            definitions: [
                Definition(type: "noun", definition: "greeting", example: "hello there", synonym: "hi")
            ],
            similar: ["Moin"],
            examples: ["Hello world"],
            alternativeTranslations: ["Guten Tag"]
        )
        let rows = AdditionalInfoBuilder.buildRows(for: translation) { LanguageCatalog.englishName(for: $0) }
        XCTAssertEqual(rows.first?.category, "Detected language")
        XCTAssertEqual(rows.first?.text, "English")
        XCTAssertTrue(rows.contains { $0.category == "Definition" && $0.text.contains("greeting") })
        XCTAssertTrue(rows.contains { $0.category == "Alternative translations" && $0.text == "Guten Tag" })

        let md = AdditionalInfoBuilder.formatAnkiCardMarkdown(sourceText: "Hello", translation: translation)
        XCTAssertTrue(md.contains("### Hello"))
        XCTAssertTrue(md.contains("**Definitions:**"))
        XCTAssertTrue(md.contains("**Alternatives:** Guten Tag"))

        let items = [
            HistoryItem(
                id: 1,
                sourceLanguageName: "English",
                sourceLanguageCode: "en",
                targetLanguageName: "German",
                targetLanguageCode: "de",
                insertedText: "Hello, \"world\"",
                translatedText: "Hallo\nWelt",
                itemType: .history
            )
        ]
        let csv = PhrasebookExporter.exportCSV(items)
        XCTAssertTrue(csv.hasPrefix("source_lang,target_lang,source_text,translated_text"))
        XCTAssertTrue(csv.contains("\"Hello, \"\"world\"\"\""))

        let tsv = PhrasebookExporter.exportTSV(items)
        XCTAssertTrue(tsv.contains("en\tde\tHello, \"world\"\tHallo\\nWelt"))

        let jsonData = try PhrasebookExporter.exportJSON(items)
        let decoded = try PhrasebookExporter.importJSON(jsonData, type: .favorite)
        XCTAssertEqual(decoded.count, 1)
        XCTAssertEqual(decoded[0].itemType, .favorite)

        let report = AppDiagnosticsReport.build(
            preferences: prefs,
            historyStore: HistoryStore(directoryURL: FileManager.default.temporaryDirectory.appendingPathComponent("diag-\(UUID().uuidString)")),
            engines: EngineRegistry.makeAllEngines(settingsProvider: prefs)
        )
        XCTAssertEqual(report.engineCount, 19)
        XCTAssertEqual(report.selectedEngine, "Mozhi")

        let plainShare = TranslationShareFormatter.plainText(source: "Hello", target: translation, engineName: "Mozhi")
        XCTAssertTrue(plainShare.contains("Translation (Mozhi): Hallo"))
    }
}
