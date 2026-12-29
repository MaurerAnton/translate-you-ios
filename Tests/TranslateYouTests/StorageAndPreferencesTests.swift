// SPDX-License-Identifier: GPL-3.0-only

import XCTest
@testable import TranslateYouCore

final class StorageAndPreferencesTests: XCTestCase {
    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TranslateYouStorageTest-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        super.tearDown()
    }

    func testPreferencesPersistenceAndClamping() {
        let prefs = PreferencesStore.makeEphemeral()
        XCTAssertEqual(prefs.selectedEngineName, "Mozhi")
        XCTAssertTrue(prefs.historyEnabled)
        XCTAssertTrue(prefs.skipSimilarHistory)
        XCTAssertTrue(prefs.translateAutomatically)
        XCTAssertTrue(prefs.compactHistory)
        XCTAssertTrue(prefs.showAdditionalInfo)
        XCTAssertFalse(prefs.simultaneousTranslation)
        XCTAssertEqual(prefs.fetchDelay, 800.0)

        prefs.selectedEngineName = "LibreTranslate"
        prefs.historyEnabled = false
        prefs.fetchDelay = 50.0
        XCTAssertEqual(prefs.fetchDelay, 100.0)
        prefs.fetchDelay = 5000.0
        XCTAssertEqual(prefs.fetchDelay, 2000.0)
        prefs.fetchDelay = 400.0
        XCTAssertEqual(prefs.fetchDelay, 400.0)

        prefs.themeMode = .black
        XCTAssertEqual(prefs.themeMode, .black)

        prefs.accentColorHex = "#2563eb"
        XCTAssertEqual(prefs.accentColorHex, "2563EB")
        XCTAssertEqual(prefs.effectiveAccentColorHex, "2563EB")

        prefs.charCounterLimit = "100"
        XCTAssertEqual(prefs.charCounterLimitInt, 100)
        prefs.charCounterLimit = ""
        XCTAssertNil(prefs.charCounterLimitInt)

        let src = Language(code: "en", name: "English")
        let tgt = Language(code: "de", name: "German")
        prefs.setSourceAndTargetLanguages(source: src, target: tgt)
        XCTAssertEqual(prefs.sourceLanguage, src)
        XCTAssertEqual(prefs.targetLanguage, tgt)
    }

    func testPreferencesEngineSpecificValuesAndURLNormalization() {
        let prefs = PreferencesStore.makeEphemeral()
        let engine = LibreTranslateEngine(settingsProvider: prefs)
        engine.createOrRecreate()

        XCTAssertNil(prefs.getApiUrl(engine: engine))
        XCTAssertNil(prefs.getApiKey(engine: engine))
        XCTAssertNil(prefs.getSelectedModel(engine: engine))

        prefs.setApiUrl("libretranslate.example.org/translate", engineName: engine.name)
        XCTAssertEqual(prefs.getApiUrl(engine: engine), "https://libretranslate.example.org/translate/")

        prefs.setApiKey("key-123", engineName: engine.name)
        XCTAssertEqual(prefs.getApiKey(engine: engine), "key-123")

        prefs.setSelectedModel("libre", engineName: engine.name)
        XCTAssertEqual(prefs.getSelectedModel(engine: engine), "libre")

        prefs.setSimultaneousEnabled(true, engineName: engine.name)
        XCTAssertTrue(prefs.isSimultaneousEnabled(engineName: engine.name))

        XCTAssertNil(PreferencesStore.normalizeHexColor("bad"))
        XCTAssertNil(PreferencesStore.normalizeHexColor("#12345"))
        XCTAssertEqual(PreferencesStore.normalizeHexColor("#aabbcc"), "AABBCC")
    }

    func testHistoryStoreCRUDAndPersistenceAcrossReload() {
        let store = HistoryStore(directoryURL: tempDir)
        let first = store.insert(HistoryItem(
            sourceLanguageName: "Auto",
            sourceLanguageCode: "",
            targetLanguageName: "German",
            targetLanguageCode: "de",
            insertedText: "Hello",
            translatedText: "Hallo",
            itemType: .history
        ))
        XCTAssertEqual(first.id, 1)

        let duplicate = store.insertIfAllowed(HistoryItem(
            sourceLanguageName: "Auto",
            sourceLanguageCode: "",
            targetLanguageName: "German",
            targetLanguageCode: "de",
            insertedText: "Hello",
            translatedText: "Hallo",
            itemType: .history
        ), skipSimilar: true)
        XCTAssertNil(duplicate)

        let second = store.insertIfAllowed(HistoryItem(
            sourceLanguageName: "Auto",
            sourceLanguageCode: "",
            targetLanguageName: "French",
            targetLanguageCode: "fr",
            insertedText: "Hello",
            translatedText: "Bonjour",
            itemType: .history
        ), skipSimilar: true)
        XCTAssertEqual(second?.id, 2)

        let fav = store.insert(HistoryItem(
            sourceLanguageName: "English",
            sourceLanguageCode: "en",
            targetLanguageName: "Spanish",
            targetLanguageCode: "es",
            insertedText: "Good morning",
            translatedText: "Buenos dias",
            itemType: .favorite
        ))
        XCTAssertEqual(fav.itemType, .favorite)

        XCTAssertEqual(store.getAll(type: .history).map(\.id), [1, 2])
        XCTAssertEqual(store.getAllNewestFirst(type: .history).map(\.id), [2, 1])
        XCTAssertEqual(store.getAll(type: .favorite).map(\.id), [3])

        XCTAssertTrue(store.existsSimilar(insertedText: "hello", sourceLanguageCode: "", targetLanguageCode: "DE", itemType: .history))
        XCTAssertFalse(store.existsSimilar(insertedText: "hello", sourceLanguageCode: "", targetLanguageCode: "de", itemType: .favorite))

        XCTAssertEqual(store.search(query: "bonjour", type: .history).map(\.id), [2])
        XCTAssertEqual(store.search(query: "hello", type: .history).count, 2)

        // Reload from disk to verify persistence
        let reloaded = HistoryStore(directoryURL: tempDir)
        XCTAssertEqual(reloaded.getAll(type: .history).count, 2)
        XCTAssertEqual(reloaded.getAll(type: .favorite).count, 1)

        reloaded.delete(first)
        XCTAssertEqual(reloaded.getAll(type: .history).count, 1)
        reloaded.deleteAll(type: .favorite)
        XCTAssertTrue(reloaded.getAll(type: .favorite).isEmpty)
    }

    func testAnkiExportImportRoundTripWithQuoting() {
        let store = HistoryStore(directoryURL: tempDir)
        store.insert(HistoryItem(
            sourceLanguageName: "Auto",
            sourceLanguageCode: "",
            targetLanguageName: "English",
            targetLanguageCode: "en",
            insertedText: "Hello; \"world\"",
            translatedText: "Line one\nLine two",
            itemType: .history
        ))
        let exported = store.exportAnkiText(type: .history)
        XCTAssertTrue(exported.contains("\"Hello; \"\"world\"\"\""))

        let targetStore = HistoryStore(directoryURL: tempDir.appendingPathComponent("imported"))
        let count = targetStore.importAnkiText(exported, type: .history)
        XCTAssertEqual(count, 1)
        let imported = targetStore.getAll(type: .history).first
        XCTAssertEqual(imported?.insertedText, "Hello; \"world\"")
        XCTAssertEqual(imported?.translatedText, "Line one\nLine two")

        // Tab-separated import
        let tabCount = targetStore.importAnkiText("alpha\tbeta\ngamma\tdelta", type: .favorite)
        XCTAssertEqual(tabCount, 2)
        XCTAssertEqual(targetStore.getAll(type: .favorite).count, 2)
    }

    func testBookmarksPersistence() {
        let store = HistoryStore(directoryURL: tempDir)
        let en = Language(code: "en", name: "English")
        let ja = Language(code: "ja", name: "Japanese")

        store.saveBookmark(en)
        store.saveBookmark(en) // duplicate ignored
        store.saveBookmark(ja)
        XCTAssertEqual(store.getAllBookmarks().count, 2)
        XCTAssertTrue(store.isBookmarked(en))

        let reloaded = HistoryStore(directoryURL: tempDir)
        XCTAssertTrue(reloaded.isBookmarked(ja))

        reloaded.deleteBookmark(en)
        XCTAssertFalse(reloaded.isBookmarked(en))
        reloaded.deleteAllBookmarks()
        XCTAssertTrue(reloaded.getAllBookmarks().isEmpty)
    }
}
