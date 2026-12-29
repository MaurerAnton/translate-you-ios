// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import Combine
import UIKit

/// Main translation ViewModel ported from upstream `TranslationModel.kt`.
@MainActor
public final class TranslationViewModel: ObservableObject {
    public let preferences: PreferencesStore
    public let historyStore: HistoryStore
    public let speechService: SpeechService
    public let ocrService: VisionOCRService
    public let isMockMode: Bool

    @Published public var engines: [TranslationEngine]
    @Published public var engine: TranslationEngine
    @Published public var simTranslationEnabled: Bool
    @Published public var enabledSimEngines: [TranslationEngine]
    @Published public var availableLanguages: [Language] = []
    @Published public var sourceLanguage: Language
    @Published public var targetLanguage: Language
    @Published public var insertedText: String = "" {
        didSet {
            if insertedText != oldValue {
                enqueueTranslation()
            }
        }
    }
    @Published public var translation: Translation = Translation("")
    @Published public var translatedTexts: [String: Translation] = [:]
    @Published public var bookmarkedLanguages: [Language] = []
    @Published public var translating: Bool = false
    @Published public var languagesLoadInProgress: Bool = false
    @Published public var lastErrorMessage: String?
    @Published public var lastErrorIsImportant: Bool = false
    @Published public var annotatedImageResult: AnnotatedImageResult?
    @Published public var annotatedImageTranslationsLoading: Bool = false
    @Published public var alreadyAutoFocusedInputField: Bool = false
    @Published public var currentEngineLanguagesLoaded: Bool = false

    private var autoTranslateTask: Task<Void, Never>?
    private var simTranslationTasks: [Task<Void, Never>] = []
    private var activeTranslationTask: Task<Void, Never>?

    public init(
        preferences: PreferencesStore,
        historyStore: HistoryStore,
        speechService: SpeechService = SpeechService(),
        ocrService: VisionOCRService = VisionOCRService(),
        transport: EngineTransport = .shared,
        engines: [TranslationEngine]? = nil,
        mockEngines: Bool = false
    ) {
        self.preferences = preferences
        self.historyStore = historyStore
        self.speechService = speechService
        self.ocrService = ocrService
        self.isMockMode = mockEngines

        let resolvedEngines: [TranslationEngine]
        if let engines {
            resolvedEngines = engines
        } else if mockEngines {
            resolvedEngines = EngineRegistry.makeMockEngines(settingsProvider: preferences, transport: transport)
        } else {
            resolvedEngines = EngineRegistry.makeAllEngines(settingsProvider: preferences, transport: transport)
        }

        self.engines = resolvedEngines
        let savedEngineName = preferences.selectedEngineName
        let selected = resolvedEngines.first(where: { $0.name == savedEngineName }) ?? resolvedEngines[0]
        self.engine = selected
        self.simTranslationEnabled = preferences.simultaneousTranslation
        self.enabledSimEngines = resolvedEngines.filter { preferences.isSimultaneousEnabled(engineName: $0.name) }
        self.sourceLanguage = preferences.sourceLanguage
        self.targetLanguage = preferences.targetLanguage
        self.translatedTexts = Dictionary(uniqueKeysWithValues: resolvedEngines.map { ($0.name, Translation("")) })
        self.bookmarkedLanguages = historyStore.getAllBookmarks().map { $0.toLanguage() }

        for item in resolvedEngines {
            item.createOrRecreate()
        }
    }

    /// Returns the language most frequently detected across main or simultaneous results.
    public func mostDetectedLanguage() -> Language? {
        if !simTranslationEnabled {
            guard let detected = translation.detectedLanguage, !detected.isEmpty else { return nil }
            return findLanguage(code: detected)
        }
        let codes = translatedTexts.values
            .compactMap { $0.detectedLanguage }
            .filter { !$0.isEmpty }
        guard !codes.isEmpty else { return nil }

        var counts: [String: Int] = [:]
        for code in codes {
            counts[code, default: 0] += 1
        }
        guard let mostCommon = counts.max(by: { $0.value < $1.value })?.key else { return nil }
        return findLanguage(code: mostCommon)
    }

    public func findLanguage(code: String) -> Language? {
        let target = code.lowercased()
        return availableLanguages.first { $0.code.lowercased() == target }
            ?? LanguageCatalog.allLanguages.first { $0.code.lowercased() == target }
    }

    public func languageDisplayName(for code: String) -> String {
        if code.isEmpty { return "Auto" }
        if let exact = availableLanguages.first(where: { $0.code.lowercased() == code.lowercased() }) {
            return exact.name
        }
        return LanguageCatalog.englishName(for: code)
    }

    // MARK: - Translation Triggering

    public func enqueueTranslation() {
        guard preferences.translateAutomatically else { return }
        guard !insertedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        autoTranslateTask?.cancel()
        let snapshotText = insertedText
        let delayMs = Int(preferences.fetchDelay)
        autoTranslateTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(max(delayMs, 0)) * 1_000_000)
            guard !Task.isCancelled else { return }
            guard let self else { return }
            if self.insertedText == snapshotText {
                self.translateNow()
            }
        }
    }

    public func translateNow(cancelOnUnsupportedLanguages: Bool = true) {
        autoTranslateTask?.cancel()

        let trimmedText = insertedText
        if trimmedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || targetLanguage == sourceLanguage {
            translation = Translation("")
            translatedTexts = Dictionary(uniqueKeysWithValues: engines.map { ($0.name, Translation("")) })
            translating = false
            return
        }

        preferences.setSourceAndTargetLanguages(source: sourceLanguage, target: targetLanguage)

        // Validate engine supports selected languages when language list is loaded
        if cancelOnUnsupportedLanguages && currentEngineLanguagesLoaded && !availableLanguages.isEmpty {
            let sourceUnsupported = (sourceLanguage.code.isEmpty && !engine.supportsLanguageDetection) ||
                (!sourceLanguage.code.isEmpty && !availableLanguages.contains { $0.code == sourceLanguage.code })
            if sourceUnsupported {
                reportError(
                    "Engine doesn't support language \(sourceLanguage.code.isEmpty ? "Auto" : sourceLanguage.name)",
                    important: false
                )
                return
            }
            if !availableLanguages.contains(where: { $0.code == targetLanguage.code }) {
                reportError(
                    "Engine doesn't support language \(targetLanguage.name)",
                    important: false
                )
                return
            }
        }

        translating = true
        lastErrorMessage = nil
        translatedTexts = Dictionary(uniqueKeysWithValues: engines.map { ($0.name, Translation("")) })

        let activeEngine = engine
        let textToTranslate = insertedText
        let srcCode: String? = sourceLanguage.code.isEmpty ? nil : sourceLanguage.code
        let tgtCode = targetLanguage.code
        let shouldSim = simTranslationEnabled
        let simEngines = enabledSimEngines.filter { $0.name != activeEngine.name }

        activeTranslationTask?.cancel()
        activeTranslationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await activeEngine.translate(query: textToTranslate, source: srcCode, target: tgtCode)
                guard !Task.isCancelled else { return }
                self.translating = false
                if !self.insertedText.isEmpty {
                    self.translation = result
                    self.translatedTexts[activeEngine.name] = result
                    self.saveToHistoryIfEnabled(
                        text: textToTranslate,
                        translated: result.translatedText
                    )
                }
            } catch {
                guard !Task.isCancelled else { return }
                self.translating = false
                self.reportError(error.localizedDescription, important: true)
            }
        }

        if shouldSim && !simEngines.isEmpty {
            runSimultaneousTranslations(
                enginesToRun: simEngines,
                query: textToTranslate,
                source: srcCode,
                target: tgtCode
            )
        }
    }

    private func runSimultaneousTranslations(
        enginesToRun: [TranslationEngine],
        query: String,
        source: String?,
        target: String
    ) {
        simTranslationTasks.forEach { $0.cancel() }
        simTranslationTasks = enginesToRun.map { simEngine in
            Task { [weak self] in
                guard let self else { return }
                do {
                    let result = try await simEngine.translate(query: query, source: source, target: target)
                    guard !Task.isCancelled else { return }
                    self.translatedTexts[simEngine.name] = result
                } catch {
                    // Simultaneous engine errors are non-fatal (matching upstream runCatching)
                }
            }
        }
    }

    // MARK: - History & Favorites

    private func saveToHistoryIfEnabled(text: String, translated: String) {
        guard preferences.historyEnabled else { return }
        saveItem(text: text, translated: translated, type: .history)
    }

    public func saveToFavorites() {
        guard !translation.translatedText.isEmpty else { return }
        saveItem(text: insertedText, translated: translation.translatedText, type: .favorite)
    }

    private func saveItem(text: String, translated: String, type: HistoryItemType) {
        let item = HistoryItem(
            sourceLanguageName: sourceLanguage.name,
            sourceLanguageCode: sourceLanguage.code,
            targetLanguageName: targetLanguage.name,
            targetLanguageCode: targetLanguage.code,
            insertedText: text,
            translatedText: translated,
            itemType: type
        )
        historyStore.insertIfAllowed(item, skipSimilar: preferences.skipSimilarHistory)
    }

    public func clearTranslation() {
        autoTranslateTask?.cancel()
        activeTranslationTask?.cancel()
        simTranslationTasks.forEach { $0.cancel() }
        insertedText = ""
        translation = Translation("")
        translatedTexts = Dictionary(uniqueKeysWithValues: engines.map { ($0.name, Translation("")) })
        translating = false
        lastErrorMessage = nil
    }

    // MARK: - Languages & Engine Management

    public func fetchLanguages() async {
        languagesLoadInProgress = true
        let activeEngine = engine
        do {
            let fetched = try await activeEngine.getLanguages()
            // Guard against stale fetch if engine switched mid-flight
            guard activeEngine.name == engine.name else { return }
            availableLanguages = fetched.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            currentEngineLanguagesLoaded = true
            sourceLanguage = replaceLanguageName(sourceLanguage)
            targetLanguage = replaceLanguageName(targetLanguage)
            languagesLoadInProgress = false
        } catch {
            languagesLoadInProgress = false
            currentEngineLanguagesLoaded = false
            reportError(error.localizedDescription, important: true)
        }
    }

    public func replaceLanguageName(_ language: Language) -> Language {
        if language.code.isEmpty {
            return Language.auto
        }
        if let match = availableLanguages.first(where: { $0.code.lowercased() == language.code.lowercased() }) {
            return match
        }
        return language
    }

    public func setCurrentEngine(_ newEngine: TranslationEngine) {
        preferences.selectedEngineName = newEngine.name
        engine = newEngine
        currentEngineLanguagesLoaded = false
        newEngine.createOrRecreate()
    }

    public func selectSimEngineResult(engineName: String) {
        guard let found = engines.first(where: { $0.name == engineName }),
              let result = translatedTexts[engineName],
              !result.translatedText.isEmpty else {
            return
        }
        setCurrentEngine(found)
        translation = result
    }

    public func refresh() {
        let savedName = preferences.selectedEngineName
        let newSelected = engines.first(where: { $0.name == savedName }) ?? engines[0]
        if newSelected != engine {
            engine = newSelected
            currentEngineLanguagesLoaded = false
            enqueueTranslation()
        }
        enabledSimEngines = engines.filter { preferences.isSimultaneousEnabled(engineName: $0.name) }
        simTranslationEnabled = preferences.simultaneousTranslation
        bookmarkedLanguages = historyStore.getAllBookmarks().map { $0.toLanguage() }
        Task {
            await fetchLanguages()
        }
    }

    public func toggleBookmark(_ language: Language) {
        guard !language.code.isEmpty else { return }
        if let idx = bookmarkedLanguages.firstIndex(of: language) {
            bookmarkedLanguages.remove(at: idx)
            historyStore.deleteBookmark(language)
        } else {
            bookmarkedLanguages.append(language)
            historyStore.saveBookmark(language)
        }
    }

    public func swapLanguages() {
        guard !availableLanguages.isEmpty || sourceLanguage.code.isEmpty == false else { return }
        let previousTarget = targetLanguage
        let newSource: Language
        if sourceLanguage.code.isEmpty {
            guard let detected = mostDetectedLanguage() else { return }
            newSource = detected
        } else {
            newSource = sourceLanguage
        }
        sourceLanguage = previousTarget
        targetLanguage = newSource

        if !translation.translatedText.isEmpty {
            insertedText = translation.translatedText
            translation = Translation("")
        }
        translateNow()
    }

    public func applyHistoryItem(_ item: HistoryItem) {
        let src = availableLanguages.first(where: { $0.code.lowercased() == item.sourceLanguageCode.lowercased() })
            ?? LanguageCatalog.allLanguages.first(where: { $0.code.lowercased() == item.sourceLanguageCode.lowercased() })
            ?? Language(code: item.sourceLanguageCode, name: item.sourceLanguageName)
        sourceLanguage = src

        let tgt = availableLanguages.first(where: { $0.code.lowercased() == item.targetLanguageCode.lowercased() })
            ?? LanguageCatalog.allLanguages.first(where: { $0.code.lowercased() == item.targetLanguageCode.lowercased() })
            ?? Language(code: item.targetLanguageCode, name: item.targetLanguageName)
        targetLanguage = tgt

        insertedText = item.insertedText
        translateNow()
    }

    // MARK: - OCR Image Translation

    public func processImage(_ image: UIImage) async {
        do {
            let result = try await ocrService.recognizeText(
                in: image,
                preferredLanguageCode: sourceLanguage.code.isEmpty ? nil : sourceLanguage.code
            )
            guard !result.fullText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                reportError("No text was detected in the selected image.", important: false)
                return
            }
            annotatedImageResult = result
            annotatedImageTranslationsLoading = true

            let activeEngine = engine
            let srcCode: String? = sourceLanguage.code.isEmpty ? nil : sourceLanguage.code
            let tgtCode = targetLanguage.code
            var translatedComponents: [AnnotatedTextComponent] = []
            for comp in result.components {
                let translated: String
                if let res = try? await activeEngine.translate(query: comp.text, source: srcCode, target: tgtCode) {
                    translated = res.translatedText
                } else {
                    translated = comp.text
                }
                translatedComponents.append(
                    AnnotatedTextComponent(
                        id: comp.id,
                        x: comp.x,
                        y: comp.y,
                        width: comp.width,
                        height: comp.height,
                        text: translated
                    )
                )
            }
            annotatedImageResult = AnnotatedImageResult(
                id: result.id,
                components: translatedComponents,
                fullText: result.fullText
            )
            annotatedImageTranslationsLoading = false
        } catch {
            annotatedImageTranslationsLoading = false
            reportError(error.localizedDescription, important: false)
        }
    }

    // MARK: - Text-to-Speech

    public func playAudio(languageCode: String, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let activeEngine = engine
        let cacheKey = "\(activeEngine.name)|\(languageCode)|\(trimmed)|\(activeEngine.effectiveUrl)"

        if activeEngine.supportsAudio && !languageCode.isEmpty {
            Task { [weak self] in
                guard let self else { return }
                if let cached = self.speechService.cachedAudio(for: cacheKey) {
                    _ = self.speechService.playRemoteAudio(data: cached, cacheKey: cacheKey)
                    return
                }
                if let data = try? await activeEngine.getAudioFile(lang: languageCode, query: trimmed), !data.isEmpty {
                    _ = self.speechService.playRemoteAudio(data: data, cacheKey: cacheKey)
                    return
                }
                // Fallback to native TTS if engine audio failed
                let ok = self.speechService.speak(text: trimmed, languageCode: languageCode)
                if !ok {
                    self.reportError("Language is not supported!", important: false)
                }
            }
        } else {
            let ok = speechService.speak(text: trimmed, languageCode: languageCode)
            if !ok {
                reportError("Language is not supported!", important: false)
            }
        }
    }

    public func reportError(_ message: String, important: Bool) {
        lastErrorMessage = message
        lastErrorIsImportant = important
    }

    public func clearError() {
        lastErrorMessage = nil
        lastErrorIsImportant = false
    }
}
