// SPDX-License-Identifier: GPL-3.0-only

import XCTest
import UIKit
@testable import TranslateYouCore

final class ViewModelIntegrationTests: XCTestCase {
    private var tempDir: URL!
    private var prefs: PreferencesStore!
    private var store: HistoryStore!
    private var transport: EngineTransport!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TranslateYouVMTest-\(UUID().uuidString)", isDirectory: true)
        prefs = PreferencesStore.makeEphemeral()
        store = HistoryStore(directoryURL: tempDir, preferences: prefs)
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

    private func waitUntil(timeout: TimeInterval = 2.0, condition: @escaping @MainActor () -> Bool) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await condition() { return }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    @MainActor
    func testTranslationViewModelEndToEndAndHistoryPersistence() async {
        let vm = TranslationViewModel(
            preferences: prefs,
            historyStore: store,
            transport: transport,
            mockEngines: true
        )
        await vm.fetchLanguages()
        XCTAssertEqual(vm.availableLanguages.count, 9)
        XCTAssertTrue(vm.currentEngineLanguagesLoaded)

        vm.sourceLanguage = Language(code: "en", name: "English")
        vm.targetLanguage = Language(code: "de", name: "German")
        vm.insertedText = "Hello world"
        vm.translateNow()

        await waitUntil { !vm.translating && !vm.translation.translatedText.isEmpty }
        XCTAssertTrue(vm.translation.translatedText.contains("Mozhi result"))
        XCTAssertTrue(vm.translation.translatedText.contains("Hello world"))
        XCTAssertEqual(vm.translation.detectedLanguage, "en")
        XCTAssertEqual(store.getAll(type: .history).count, 1)
        XCTAssertEqual(store.getAll(type: .history).first?.translatedText, vm.translation.translatedText)

        // Favorites
        vm.saveToFavorites()
        XCTAssertEqual(store.getAll(type: .favorite).count, 1)

        // Clear translation
        vm.clearTranslation()
        XCTAssertEqual(vm.insertedText, "")
        XCTAssertEqual(vm.translation.translatedText, "")
    }

    @MainActor
    func testUnsupportedLanguageValidation() async {
        let vm = TranslationViewModel(
            preferences: prefs,
            historyStore: store,
            transport: transport,
            mockEngines: true
        )
        await vm.fetchLanguages()
        vm.sourceLanguage = Language(code: "en", name: "English")
        vm.targetLanguage = Language(code: "sw", name: "Swahili") // Not in mock engine languages
        vm.insertedText = "Hello"
        vm.translateNow()

        XCTAssertNotNil(vm.lastErrorMessage)
        XCTAssertTrue(vm.lastErrorMessage?.contains("Swahili") == true)
    }

    @MainActor
    func testSimultaneousTranslationAndEngineSelection() async {
        prefs.simultaneousTranslation = true
        prefs.setSimultaneousEnabled(true, engineName: "Mozhi")
        prefs.setSimultaneousEnabled(true, engineName: "LibreTranslate")
        prefs.setSimultaneousEnabled(true, engineName: "Lingva")

        let vm = TranslationViewModel(
            preferences: prefs,
            historyStore: store,
            transport: transport,
            mockEngines: true
        )
        await vm.fetchLanguages()
        vm.sourceLanguage = Language(code: "en", name: "English")
        vm.targetLanguage = Language(code: "de", name: "German")
        vm.insertedText = "Good morning"
        vm.translateNow()

        await waitUntil {
            !vm.translatedTexts["Mozhi", default: Translation("")].translatedText.isEmpty &&
                !vm.translatedTexts["LibreTranslate", default: Translation("")].translatedText.isEmpty &&
                !vm.translatedTexts["Lingva", default: Translation("")].translatedText.isEmpty
        }
        XCTAssertTrue(vm.translatedTexts["Mozhi"]?.translatedText.contains("Mozhi result") == true)
        XCTAssertTrue(vm.translatedTexts["LibreTranslate"]?.translatedText.contains("Libre result") == true)
        XCTAssertTrue(vm.translatedTexts["Lingva"]?.translatedText.contains("Lingva result") == true)
        XCTAssertEqual(vm.mostDetectedLanguage(), Language(code: "en", name: "English"))

        vm.selectSimEngineResult(engineName: "LibreTranslate")
        XCTAssertEqual(vm.engine.name, "LibreTranslate")
        XCTAssertTrue(vm.translation.translatedText.contains("Libre result"))
    }

    @MainActor
    func testSwapLanguagesWithAutoDetection() async {
        let vm = TranslationViewModel(
            preferences: prefs,
            historyStore: store,
            transport: transport,
            mockEngines: true
        )
        await vm.fetchLanguages()
        vm.sourceLanguage = .auto
        vm.targetLanguage = Language(code: "de", name: "German")
        vm.insertedText = "Hello"
        vm.translateNow()

        await waitUntil { !vm.translation.translatedText.isEmpty }
        XCTAssertEqual(vm.translation.detectedLanguage, "en")

        vm.swapLanguages()
        XCTAssertEqual(vm.sourceLanguage.code, "de")
        XCTAssertEqual(vm.targetLanguage.code, "en")
        XCTAssertTrue(vm.insertedText.contains("Mozhi result"))
    }

    @MainActor
    func testSettingsViewModelAndOCRViewModel() {
        let engines = EngineRegistry.makeAllEngines(settingsProvider: prefs, transport: transport)
        let settingsVM = SettingsViewModel(preferences: prefs, engines: engines)

        settingsVM.selectEngine("LibreTranslate")
        XCTAssertEqual(settingsVM.selectedEngineName, "LibreTranslate")
        XCTAssertEqual(prefs.selectedEngineName, "LibreTranslate")

        XCTAssertTrue(settingsVM.saveInstanceUrl("https://custom-lt.example.org/", for: "LibreTranslate"))
        XCTAssertEqual(settingsVM.instanceUrl(for: "LibreTranslate"), "https://custom-lt.example.org/")
        XCTAssertFalse(settingsVM.saveInstanceUrl("not a valid url ://", for: "LibreTranslate"))
        XCTAssertNotNil(settingsVM.lastValidationMessage)

        settingsVM.saveApiKey("abc123", for: "LibreTranslate")
        XCTAssertEqual(settingsVM.apiKey(for: "LibreTranslate"), "abc123")

        settingsVM.saveSelectedModel("libre", for: "Mozhi")
        XCTAssertEqual(settingsVM.selectedModel(for: "Mozhi"), "libre")

        settingsVM.setSimultaneousEnabled(true, for: "Lingva")
        XCTAssertTrue(settingsVM.simultaneousEngineFlags["Lingva"] ?? false)

        settingsVM.updateThemeMode(.dark)
        XCTAssertEqual(prefs.themeMode, .dark)

        settingsVM.updateAccentColorHex("#8257cc")
        XCTAssertEqual(prefs.accentColorHex, "8257CC")

        settingsVM.updateFetchDelay(1500)
        XCTAssertEqual(prefs.fetchDelay, 1500)
        settingsVM.updateCharCounterLimit("300")
        XCTAssertEqual(prefs.charCounterLimitInt, 300)

        let ocrVM = OCRViewModel(preferences: prefs)
        XCTAssertGreaterThanOrEqual(ocrVM.availableLanguages.count, 30)
        ocrVM.searchQuery = "Japanese"
        XCTAssertEqual(ocrVM.filteredLanguages.map(\.code), ["ja-JP"])
        ocrVM.selectPreferredSource("de-DE")
        XCTAssertEqual(ocrVM.visionLanguageCode(), "de")
    }

    @MainActor
    func testHistoryViewModelOperations() {
        store.insert(HistoryItem(
            sourceLanguageName: "Auto",
            sourceLanguageCode: "",
            targetLanguageName: "German",
            targetLanguageCode: "de",
            insertedText: "Hello",
            translatedText: "Hallo",
            itemType: .history
        ))
        let vm = HistoryViewModel(store: store, itemType: .history)
        XCTAssertEqual(vm.items.count, 1)

        vm.searchQuery = "hallo"
        XCTAssertEqual(vm.filteredItems.count, 1)
        vm.searchQuery = "nomatch"
        XCTAssertTrue(vm.filteredItems.isEmpty)
        vm.searchQuery = ""

        let exported = vm.exportAnkiText()
        XCTAssertEqual(exported, "Hello;Hallo")

        vm.clearItems()
        XCTAssertTrue(vm.items.isEmpty)
        XCTAssertEqual(vm.importAnkiText("Bonjour;Hello"), 1)
        XCTAssertEqual(vm.items.count, 1)
    }

    @MainActor
    func testAppContainerMockModeConfiguration() {
        let container = AppContainer(isUITestingMockMode: true, transport: transport)
        XCTAssertTrue(container.isUITestingMockMode)
        XCTAssertEqual(container.translationViewModel.engines.count, 3)
        XCTAssertEqual(container.translationViewModel.engine.name, "Mozhi")
        XCTAssertEqual(container.preferences.fetchDelay, 150.0)
    }
}
