// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import PhotosUI
import UIKit
import TranslateYouCore

/// Main translation screen matching upstream `TranslationPage.kt`, `TranslationComponent.kt`, `TopBar.kt`, `AdditionalInfoComponent.kt`.
struct TranslationPage: View {
    @ObservedObject var viewModel: TranslationViewModel
    let palette: TranslatePalette
    let navigate: (AppDestination) -> Void

    @State private var showMenu = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showImagePreview = false
    @State private var showLanguageSelectorForSource = false
    @State private var showLanguageSelectorForTarget = false
    @State private var copiedSource = false
    @State private var copiedTarget = false
    @State private var savedFavorite = false
    @State private var pendingSharedText: String?
    @State private var showVoiceSheet = false
    @State private var showDetailsSheet = false
    @FocusState private var sourceFocused: Bool

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                if let errorMsg = viewModel.lastErrorMessage, !errorMsg.isEmpty {
                    errorBanner(errorMsg)
                }

                if let sharedText = pendingSharedText, !sharedText.isEmpty {
                    SharedIntentBanner(
                        text: sharedText,
                        palette: palette,
                        onTranslate: {
                            viewModel.insertedText = sharedText
                            pendingSharedText = nil
                            viewModel.translateNow()
                        },
                        onDismiss: {
                            pendingSharedText = nil
                        }
                    )
                }

                ScrollView {
                    VStack(spacing: 12) {
                        translationCard
                        if viewModel.simTranslationEnabled {
                            simultaneousResultsSection
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 14)
                }

                languageSelectionBar
            }
        }
        .navigationBarHidden(true)
        .onOpenURL { url in
            if let parsed = TextFormatting.parseSharedInput(url: url) {
                if let src = parsed.source, !src.isEmpty {
                    viewModel.sourceLanguage = Language(code: src, name: LanguageCatalog.englishName(for: src))
                }
                if let tgt = parsed.target, !tgt.isEmpty {
                    viewModel.targetLanguage = Language(code: tgt, name: LanguageCatalog.englishName(for: tgt))
                }
                pendingSharedText = parsed.text
            }
        }
        .photosPicker(
            isPresented: $showImagePickerBridge,
            selection: $selectedPhotoItem,
            matching: .images
        )
        .onChange(of: selectedPhotoItem) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    await viewModel.processImage(image)
                    showImagePreview = viewModel.annotatedImageResult != nil
                }
            }
        }
        .sheet(isPresented: $showLanguageSelectorForSource) {
            LanguageSelectorView(
                title: "Translate from",
                availableLanguages: viewModel.availableLanguages,
                selectedLanguage: viewModel.sourceLanguage,
                autoLanguageEnabled: viewModel.engine.supportsLanguageDetection,
                bookmarkedLanguages: viewModel.bookmarkedLanguages,
                palette: palette,
                onSelect: { lang in
                    if lang == viewModel.targetLanguage && !lang.code.isEmpty {
                        viewModel.targetLanguage = viewModel.sourceLanguage
                    }
                    viewModel.sourceLanguage = lang
                    viewModel.translateNow()
                },
                onToggleBookmark: { lang in
                    viewModel.toggleBookmark(lang)
                }
            )
        }
        .sheet(isPresented: $showLanguageSelectorForTarget) {
            LanguageSelectorView(
                title: "Translate to",
                availableLanguages: viewModel.availableLanguages,
                selectedLanguage: viewModel.targetLanguage,
                autoLanguageEnabled: false,
                bookmarkedLanguages: viewModel.bookmarkedLanguages,
                palette: palette,
                onSelect: { lang in
                    if lang == viewModel.sourceLanguage && !lang.code.isEmpty {
                        viewModel.sourceLanguage = viewModel.targetLanguage
                    }
                    viewModel.targetLanguage = lang
                    viewModel.translateNow()
                },
                onToggleBookmark: { lang in
                    viewModel.toggleBookmark(lang)
                }
            )
        }
        .sheet(isPresented: $showImagePreview) {
            if let result = viewModel.annotatedImageResult {
                ImageOCRPreviewSheet(
                    result: result,
                    isLoading: viewModel.annotatedImageTranslationsLoading,
                    palette: palette,
                    onConfirm: { text in
                        viewModel.insertedText = text
                        showImagePreview = false
                        viewModel.translateNow()
                    },
                    onDismiss: {
                        viewModel.annotatedImageResult = nil
                        showImagePreview = false
                    }
                )
            }
        }
        .sheet(isPresented: $showVoiceSheet) {
            VoiceInputSheet(palette: palette) { transcript in
                viewModel.insertedText = transcript
                viewModel.translateNow()
            }
        }
        .sheet(isPresented: $showDetailsSheet) {
            DictionaryBreakdownSheet(
                sourceText: viewModel.insertedText,
                translation: viewModel.translation,
                engineName: viewModel.engine.name,
                palette: palette,
                onDismiss: { showDetailsSheet = false }
            )
        }
    }

    @State private var showImagePickerBridge = false

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 4) {
            Text("Translate You")
                .font(.title2.weight(.bold))
                .foregroundStyle(palette.primary)
                .accessibilityIdentifier("app-title-label")

            Spacer()

            if viewModel.insertedText.isEmpty {
                Button {
                    if let pasted = ClipboardHelper.paste() {
                        viewModel.insertedText = pasted
                        viewModel.translateNow()
                    }
                } label: {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 18))
                        .frame(width: 36, height: 36)
                }
                .accessibilityLabel("Paste")
                .accessibilityIdentifier("paste-clipboard-button")
                .foregroundStyle(palette.onBackground)

                Button {
                    showVoiceSheet = true
                } label: {
                    Image(systemName: "mic")
                        .font(.system(size: 18))
                        .frame(width: 36, height: 36)
                }
                .accessibilityLabel("Voice Input")
                .accessibilityIdentifier("voice-input-button")
                .foregroundStyle(palette.onBackground)

                Button {
                    showImagePickerBridge = true
                } label: {
                    Image(systemName: "photo")
                        .font(.system(size: 18))
                        .frame(width: 36, height: 36)
                }
                .accessibilityLabel("Translation from Image")
                .accessibilityIdentifier("open-image-picker-button")
                .foregroundStyle(palette.onBackground)
            }

            if !viewModel.translation.translatedText.isEmpty {
                Button {
                    viewModel.saveToFavorites()
                    savedFavorite = true
                } label: {
                    Image(systemName: savedFavorite ? "heart.fill" : "heart")
                        .font(.system(size: 18))
                        .frame(width: 36, height: 36)
                        .foregroundStyle(savedFavorite ? palette.error : palette.onBackground)
                }
                .accessibilityLabel("Favorite")
                .accessibilityIdentifier("favorite-translation-button")
            }

            if !viewModel.insertedText.isEmpty {
                Button {
                    viewModel.clearTranslation()
                    savedFavorite = false
                } label: {
                    Image(systemName: "xmark.circle")
                        .font(.system(size: 18))
                        .frame(width: 36, height: 36)
                }
                .accessibilityLabel("Clear")
                .accessibilityIdentifier("clear-translation-button")
                .foregroundStyle(palette.onBackground)
            }

            Menu {
                Button {
                    navigate(.settings)
                } label: {
                    Label("Settings", systemImage: "slider.horizontal.3")
                }
                .accessibilityIdentifier("menu-settings-button")

                Button {
                    navigate(.history)
                } label: {
                    Label("History", systemImage: "clock.arrow.circlepath")
                }
                .accessibilityIdentifier("menu-history-button")

                Button {
                    navigate(.favorites)
                } label: {
                    Label("Favorites", systemImage: "heart")
                }
                .accessibilityIdentifier("menu-favorites-button")

                Button {
                    navigate(.about)
                } label: {
                    Label("About", systemImage: "info.circle")
                }
                .accessibilityIdentifier("menu-about-button")
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 20))
                    .frame(width: 38, height: 38)
            }
            .accessibilityLabel("More options")
            .accessibilityIdentifier("topbar-menu-button")
            .foregroundStyle(palette.onBackground)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(palette.surface)
        .overlay(alignment: .bottom) {
            Rectangle().fill(palette.divider).frame(height: 0.5)
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(palette.error)
            Text(message)
                .font(.footnote)
                .foregroundStyle(palette.onBackground)
                .lineLimit(3)
            Spacer()
            if viewModel.lastErrorIsImportant {
                Button("Settings") {
                    viewModel.clearError()
                    navigate(.settings)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(palette.primary)
            }
            Button {
                viewModel.clearError()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.onSurfaceVariant)
            }
            .accessibilityIdentifier("dismiss-error-button")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(palette.error.opacity(0.12))
    }

    // MARK: - Translation Card

    private var translationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Source field header actions
            sourceHeaderRow

            ZStack(alignment: .topLeading) {
                if viewModel.insertedText.isEmpty {
                    Text("Enter text")
                        .font(.body)
                        .foregroundStyle(palette.onSurfaceVariant.opacity(0.7))
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $viewModel.insertedText)
                    .font(.body)
                    .foregroundStyle(sourceTextColor)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 96, maxHeight: 150)
                    .focused($sourceFocused)
                    .accessibilityIdentifier("source-text-editor")
            }
            .padding(6)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(palette.divider, lineWidth: 0.8)
            )

            if let limit = absolutePreferencesCharLimit, viewModel.insertedText.count >= limit {
                Text("\(viewModel.insertedText.count) / \(limit) characters")
                    .font(.caption2)
                    .foregroundStyle(palette.error)
                    .accessibilityIdentifier("char-warning-label")
            }

            if viewModel.translating {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(palette.primary)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("translation-progress-view")
            } else {
                HStack {
                    Spacer()
                    Capsule()
                        .fill(palette.divider)
                        .frame(width: 64, height: 2)
                    Spacer()
                }
                .padding(.vertical, 4)
            }

            if viewModel.insertedText.isNotBlank && !viewModel.preferences.translateAutomatically {
                Button {
                    viewModel.translateNow()
                } label: {
                    Label("Translate", systemImage: "globe")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(palette.primary)
                        .foregroundStyle(palette.onPrimary)
                        .clipShape(Capsule())
                }
                .accessibilityIdentifier("translate-now-button")
            }

            // Output section
            if !viewModel.simTranslationEnabled {
                outputField(
                    translation: viewModel.translation,
                    engineName: viewModel.engine.name,
                    isSimultaneousCard: false
                )
            }

            if viewModel.preferences.showAdditionalInfo && !viewModel.simTranslationEnabled {
                additionalInfoView(for: viewModel.translation)
            }

            if !viewModel.translation.translatedText.isEmpty {
                Button {
                    showDetailsSheet = true
                } label: {
                    Label("Open Dictionary & Flashcard Details", systemImage: "book")
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(palette.primaryContainer)
                        .foregroundStyle(palette.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .accessibilityIdentifier("open-details-sheet-button")
            }
        }
        .padding(16)
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(palette.divider, lineWidth: 0.6)
        )
    }

    private var absolutePreferencesCharLimit: Int? {
        viewModel.preferences.charCounterLimitInt
    }

    private var sourceTextColor: Color {
        if let limit = absolutePreferencesCharLimit, viewModel.insertedText.count >= limit {
            return palette.error
        }
        return palette.onBackground
    }

    private var sourceHeaderRow: some View {
        HStack(spacing: 6) {
            Button {
                showLanguageSelectorForSource = true
            } label: {
                HStack(spacing: 4) {
                    Text(viewModel.sourceLanguage.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(palette.primaryContainer)
                .foregroundStyle(palette.primary)
                .clipShape(Capsule())
            }
            .accessibilityIdentifier("source-language-button")

            Button {
                viewModel.swapLanguages()
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 34, height: 34)
                    .foregroundStyle(palette.onBackground)
            }
            .accessibilityLabel("Swap languages")
            .accessibilityIdentifier("swap-languages-button")

            Spacer()

            if let detected = viewModel.translation.detectedLanguage, !detected.isEmpty, viewModel.sourceLanguage.code.isEmpty {
                PillBadge(
                    text: "Detected: \(viewModel.languageDisplayName(for: detected))",
                    foreground: palette.tertiary,
                    background: palette.tertiaryContainer
                )
                .accessibilityIdentifier("detected-language-badge")
            }

            if !viewModel.insertedText.isEmpty {
                Button {
                    UIPasteboard.general.string = viewModel.insertedText
                    copiedSource = true
                } label: {
                    Image(systemName: copiedSource ? "checkmark.circle.fill" : "doc.on.doc")
                        .font(.system(size: 16))
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Copy")
                .accessibilityIdentifier("copy-source-button")
                .foregroundStyle(palette.onSurfaceVariant)

                if viewModel.engine.supportsAudio || viewModel.speechService.isNativeTTSAvailable {
                    Button {
                        viewModel.playAudio(
                            languageCode: viewModel.sourceLanguage.code.isEmpty
                                ? (viewModel.translation.detectedLanguage ?? "en")
                                : viewModel.sourceLanguage.code,
                            text: viewModel.insertedText
                        )
                    } label: {
                        Image(systemName: "speaker.wave.2")
                            .font(.system(size: 16))
                            .frame(width: 32, height: 32)
                    }
                    .accessibilityLabel("Speak source")
                    .accessibilityIdentifier("speak-source-button")
                    .foregroundStyle(palette.onSurfaceVariant)
                }
            }
        }
    }

    @ViewBuilder
    private func outputField(translation: Translation, engineName: String, isSimultaneousCard: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if isSimultaneousCard {
                    Button {
                        viewModel.selectSimEngineResult(engineName: engineName)
                    } label: {
                        Text(engineName)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(palette.primaryContainer)
                            .foregroundStyle(palette.primary)
                            .clipShape(Capsule())
                    }
                    .accessibilityIdentifier("sim-engine-badge-\(engineName)")
                }

                Button {
                    showLanguageSelectorForTarget = true
                } label: {
                    HStack(spacing: 4) {
                        Text(viewModel.targetLanguage.name)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.caption2)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(palette.primaryContainer)
                    .foregroundStyle(palette.primary)
                    .clipShape(Capsule())
                }
                .accessibilityIdentifier(isSimultaneousCard ? "sim-target-language-button-\(engineName)" : "target-language-button")

                Spacer()

                if !translation.translatedText.isEmpty {
                    Button {
                        UIPasteboard.general.string = translation.translatedText
                        copiedTarget = true
                    } label: {
                        Image(systemName: copiedTarget ? "checkmark.circle.fill" : "doc.on.doc")
                            .font(.system(size: 16))
                            .frame(width: 32, height: 32)
                    }
                    .accessibilityLabel("Copy translation")
                    .accessibilityIdentifier(isSimultaneousCard ? "sim-copy-result-button-\(engineName)" : "copy-translation-button")
                    .foregroundStyle(palette.onSurfaceVariant)

                    ShareLink(item: translation.translatedText) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16))
                            .frame(width: 32, height: 32)
                    }
                    .accessibilityLabel("Share translation")
                    .accessibilityIdentifier(isSimultaneousCard ? "sim-share-result-button-\(engineName)" : "share-translation-button")
                    .foregroundStyle(palette.onSurfaceVariant)

                    Button {
                        viewModel.playAudio(languageCode: viewModel.targetLanguage.code, text: translation.translatedText)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 16))
                            .frame(width: 32, height: 32)
                    }
                    .accessibilityLabel("Speak translation")
                    .accessibilityIdentifier(isSimultaneousCard ? "sim-speak-result-button-\(engineName)" : "speak-translation-button")
                    .foregroundStyle(palette.primary)
                }
            }

            Text(translation.translatedText)
                .font(.title3)
                .foregroundStyle(palette.onBackground)
                .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
                .padding(10)
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(palette.divider, lineWidth: 0.8)
                )
                .accessibilityIdentifier(isSimultaneousCard ? "sim-translated-text-\(engineName)" : "translated-text-label")
                .textSelection(.enabled)
        }
    }

    @ViewBuilder
    private func additionalInfoView(for translation: Translation) -> some View {
        if translation.hasAdditionalInfo && !translation.translatedText.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                if let detected = translation.detectedLanguage, !detected.isEmpty {
                    infoRow(
                        title: "Detected language",
                        text: viewModel.languageDisplayName(for: detected),
                        id: "info-detected-language"
                    )
                }
                if let translit = translation.transliterations, !translit.isEmpty {
                    ForEach(Array(translit.indices), id: \.self) { idx in
                        infoRow(title: "Transliteration", text: translit[idx], id: "info-transliteration")
                    }
                }
                if let defs = translation.definitions, !defs.isEmpty {
                    ForEach(Array(defs.indices), id: \.self) { idx in
                        let formatted = defs[idx].formattedText
                        if !formatted.isEmpty {
                            infoRow(title: "Definition", text: formatted, id: "info-definition")
                        }
                    }
                }
                if let similar = translation.similar, !similar.isEmpty {
                    ForEach(Array(similar.indices), id: \.self) { idx in
                        infoRow(title: "Similar", text: similar[idx], id: "info-similar")
                    }
                }
                if let examples = translation.examples, !examples.isEmpty {
                    ForEach(Array(examples.indices), id: \.self) { idx in
                        infoRow(title: "Example", text: examples[idx], id: "info-example")
                    }
                }
                if let alts = translation.alternativeTranslations, !alts.isEmpty {
                    ForEach(Array(alts.indices), id: \.self) { idx in
                        infoRow(title: "Alternative translations", text: alts[idx], id: "info-alternative")
                    }
                }
            }
            .padding(12)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(palette.divider, lineWidth: 0.6)
            )
            .accessibilityIdentifier("additional-info-container")
        }
    }

    private func infoRow(title: String, text: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(palette.primary)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(palette.onBackground)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier(id)
    }

    // MARK: - Simultaneous Results

    @ViewBuilder
    private var simultaneousResultsSection: some View {
        let nonEmpty: [(name: String, result: Translation)] = viewModel.translatedTexts
            .filter { !$0.value.translatedText.isEmpty }
            .sorted { $0.key < $1.key }
            .map { (name: $0.key, result: $0.value) }

        let keys = nonEmpty.map(\.name)
        if !nonEmpty.isEmpty {
            VStack(spacing: 12) {
                ForEach(keys, id: \.self) { engineName in
                    if let result = viewModel.translatedTexts[engineName] {
                        VStack(alignment: .leading, spacing: 10) {
                            outputField(
                                translation: result,
                                engineName: engineName,
                                isSimultaneousCard: true
                            )
                            if viewModel.preferences.showAdditionalInfo {
                                additionalInfoView(for: result)
                            }
                        }
                        .padding(16)
                        .background(palette.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(palette.divider, lineWidth: 0.6)
                        )
                    }
                }
            }
            .accessibilityIdentifier("simultaneous-results-container")
        }
    }

    // MARK: - Bottom Language Bar

    private var languageSelectionBar: some View {
        HStack(spacing: 8) {
            Button {
                showLanguageSelectorForSource = true
            } label: {
                Text(viewModel.sourceLanguage.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 8)
            }
            .accessibilityIdentifier("bottom-source-language-button")

            Button {
                viewModel.swapLanguages()
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.subheadline.weight(.bold))
                    .frame(width: 38, height: 38)
                    .background(palette.primaryContainer)
                    .foregroundStyle(palette.primary)
                    .clipShape(Circle())
            }
            .accessibilityLabel("Swap languages")
            .accessibilityIdentifier("bottom-swap-button")

            Button {
                showLanguageSelectorForTarget = true
            } label: {
                Text(viewModel.targetLanguage.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 8)
            }
            .accessibilityIdentifier("bottom-target-language-button")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(palette.surface)
        .overlay(alignment: .top) {
            Rectangle().fill(palette.divider).frame(height: 0.5)
        }
    }
}

private extension String {
    var isNotBlank: Bool {
        !trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
