// SPDX-License-Identifier: GPL-3.0-only

import XCTest
@testable import TranslateYouCore

final class BatchAndBackupTests: XCTestCase {
    private var tempDir: URL!
    private var prefs: PreferencesStore!
    private var store: HistoryStore!
    private var transport: EngineTransport!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TranslateYouBatchTest-\(UUID().uuidString)", isDirectory: true)
        prefs = PreferencesStore.makeEphemeral()
        store = HistoryStore(directoryURL: tempDir)
        transport = MockURLProtocol.makeTransport()
        MockURLProtocol.requestHandler = nil
    }

    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        super.tearDown()
    }

    func testTextChunkerSplitsLongTextAndPreservesParagraphs() {
        let short = TextChunker.split("Short line.")
        XCTAssertEqual(short.count, 1)
        XCTAssertEqual(short[0].text, "Short line.")
        XCTAssertTrue(short[0].isParagraphEnd)

        let longParagraph = String(repeating: "This is a sentence. ", count: 25)
        let chunks = TextChunker.split(longParagraph, maxChunkLength: 80)
        XCTAssertGreaterThan(chunks.count, 2)
        XCTAssertTrue(chunks.allSatisfy { $0.text.count <= 120 })

        let multiParagraph = "First paragraph.\nSecond paragraph.\nThird paragraph."
        let paraChunks = TextChunker.split(multiParagraph, maxChunkLength: 20)
        XCTAssertEqual(paraChunks.count, 3)
        XCTAssertTrue(paraChunks[0].isParagraphEnd)
        XCTAssertTrue(paraChunks[1].isParagraphEnd)
        XCTAssertTrue(paraChunks[2].isParagraphEnd)
    }

    func testDocumentBatchTranslatorWithMockEngine() async throws {
        let engine = MockTranslationEngine(name: "Mozhi", settingsProvider: prefs, replyPrefix: "Batch")
        let input = "First sentence here. Second sentence here. Third sentence here."
        let translator = DocumentBatchTranslator()
        var progressSteps: [Int] = []
        let output = try await translator.translateDocument(
            text: input,
            source: "en",
            target: "de",
            using: engine,
            maxChunkLength: 35
        ) { done, _ in
            progressSteps.append(done)
        }
        XCTAssertTrue(output.contains("Batch"))
        XCTAssertGreaterThanOrEqual(progressSteps.count, 2)
        XCTAssertEqual(progressSteps.last, progressSteps.count)
    }

    func testEngineHealthCheckerReachableAndUnreachable() async {
        let mockEngine = MockTranslationEngine(name: "Mozhi", settingsProvider: prefs)
        let checker = EngineHealthChecker()
        let healthy = await checker.check(engine: mockEngine)
        XCTAssertTrue(healthy.isReachable)
        XCTAssertEqual(healthy.languageCount, 9)
        XCTAssertNil(healthy.failureReason)

        MockURLProtocol.requestHandler = { req in
            return TestRequestHelper.status(500, body: "failure", url: req.url!)
        }
        let brokenEngine = LibreTranslateEngine(settingsProvider: prefs, transport: transport)
        let unhealthy = await checker.check(engine: brokenEngine)
        XCTAssertFalse(unhealthy.isReachable)
        XCTAssertEqual(unhealthy.languageCount, 0)
        XCTAssertNotNil(unhealthy.failureReason)
    }

    func testTranslationBackupExportAndRestoreRoundTrip() throws {
        prefs.selectedEngineName = "LibreTranslate"
        prefs.themeMode = .black
        prefs.accentColorHex = "DC2626"
        prefs.fetchDelay = 600
        prefs.setApiUrl("https://lt.custom.example/", engineName: "LibreTranslate")
        prefs.setSelectedModel("libre", engineName: "Mozhi")
        prefs.setSimultaneousEnabled(true, engineName: "Lingva")
        prefs.setSourceAndTargetLanguages(
            source: Language(code: "en", name: "English"),
            target: Language(code: "ja", name: "Japanese")
        )

        store.saveBookmark(Language(code: "ja", name: "Japanese"))
        store.insert(HistoryItem(
            sourceLanguageName: "English",
            sourceLanguageCode: "en",
            targetLanguageName: "Japanese",
            targetLanguageCode: "ja",
            insertedText: "Hello",
            translatedText: "Konnichiwa",
            itemType: .history
        ))
        store.insert(HistoryItem(
            sourceLanguageName: "English",
            sourceLanguageCode: "en",
            targetLanguageName: "German",
            targetLanguageCode: "de",
            insertedText: "Thanks",
            translatedText: "Danke",
            itemType: .favorite
        ))

        let engines = EngineRegistry.makeAllEngines(settingsProvider: prefs)
        let service = TranslationBackupService(preferences: prefs, historyStore: store)
        let json = try service.exportJSONString(engines: engines)
        XCTAssertTrue(json.contains("LibreTranslate"))
        XCTAssertFalse(json.contains("apiKey"))

        // Restore into clean stores
        let cleanPrefs = PreferencesStore.makeEphemeral()
        let cleanDir = tempDir.appendingPathComponent("restored", isDirectory: true)
        let cleanStore = HistoryStore(directoryURL: cleanDir)
        let restoreService = TranslationBackupService(preferences: cleanPrefs, historyStore: cleanStore)

        let payload = try restoreService.restoreJSONData(Data(json.utf8), mergeExisting: false)
        XCTAssertEqual(payload.schemaVersion, TranslateBackupPayload.currentSchemaVersion)
        XCTAssertEqual(cleanPrefs.selectedEngineName, "LibreTranslate")
        XCTAssertEqual(cleanPrefs.themeMode, .black)
        XCTAssertEqual(cleanPrefs.accentColorHex, "DC2626")
        XCTAssertEqual(cleanPrefs.fetchDelay, 600)
        XCTAssertEqual(cleanPrefs.targetLanguage, Language(code: "ja", name: "Japanese"))
        XCTAssertTrue(cleanPrefs.isSimultaneousEnabled(engineName: "Lingva"))
        XCTAssertFalse(cleanPrefs.isSimultaneousEnabled(engineName: "Mozhi"))
        XCTAssertEqual(cleanStore.getAllBookmarks().count, 1)
        XCTAssertEqual(cleanStore.getAll(type: .history).count, 1)
        XCTAssertEqual(cleanStore.getAll(type: .favorite).count, 1)

        let ltEngine = LibreTranslateEngine(settingsProvider: cleanPrefs)
        XCTAssertEqual(cleanPrefs.getApiUrl(engine: ltEngine), "https://lt.custom.example/")

        // Invalid backup rejected
        XCTAssertThrowsError(try restoreService.decodePayload(from: Data("bad-json".utf8))) { error in
            XCTAssertEqual(error as? BackupError, .invalidPayload)
        }
    }
}
