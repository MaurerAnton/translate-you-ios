// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import Combine

/// Composition root wiring preferences, storage, engines, and ViewModels for the app and tests.
@MainActor
public final class AppContainer: ObservableObject {
    public let preferences: PreferencesStore
    public let historyStore: HistoryStore
    public let speechService: SpeechService
    public let ocrService: VisionOCRService
    public let translationViewModel: TranslationViewModel
    public let settingsViewModel: SettingsViewModel
    public let isUITestingMockMode: Bool

    public init(
        isUITestingMockMode: Bool = false,
        preferences: PreferencesStore? = nil,
        historyStore: HistoryStore? = nil,
        transport: EngineTransport = .shared
    ) {
        self.isUITestingMockMode = isUITestingMockMode

        if isUITestingMockMode {
            let suite = "TranslateYouUITest-\(UUID().uuidString)"
            let prefs = preferences ?? PreferencesStore(suiteName: suite)
            // Fast deterministic translation for UI tests
            prefs.translateAutomatically = true
            prefs.fetchDelay = 150.0
            prefs.historyEnabled = true
            prefs.skipSimilarHistory = false
            prefs.compactHistory = false
            prefs.showAdditionalInfo = true
            prefs.selectedEngineName = "Mozhi"
            prefs.simultaneousTranslation = false
            let tempDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("TranslateYouUITest-\(UUID().uuidString)", isDirectory: true)
            let store = historyStore ?? HistoryStore(directoryURL: tempDir, preferences: prefs)
            self.preferences = prefs
            self.historyStore = store
            self.speechService = SpeechService()
            self.ocrService = VisionOCRService()
            let vm = TranslationViewModel(
                preferences: prefs,
                historyStore: store,
                speechService: self.speechService,
                ocrService: self.ocrService,
                transport: transport,
                mockEngines: true
            )
            self.translationViewModel = vm
            self.settingsViewModel = SettingsViewModel(preferences: prefs, engines: vm.engines)
        } else {
            let prefs = preferences ?? PreferencesStore()
            let store = historyStore ?? HistoryStore(preferences: prefs)
            self.preferences = prefs
            self.historyStore = store
            self.speechService = SpeechService()
            self.ocrService = VisionOCRService()
            let vm = TranslationViewModel(
                preferences: prefs,
                historyStore: store,
                speechService: self.speechService,
                ocrService: self.ocrService,
                transport: transport,
                mockEngines: false
            )
            self.translationViewModel = vm
            self.settingsViewModel = SettingsViewModel(preferences: prefs, engines: vm.engines)
        }
    }

    public static func fromProcessArguments(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> AppContainer {
        let mock = arguments.contains("--uitesting-mock-engines")
        return AppContainer(isUITestingMockMode: mock)
    }
}
