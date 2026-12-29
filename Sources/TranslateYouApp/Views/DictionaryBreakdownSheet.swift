// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import UIKit
import TranslateYouCore

/// Detailed dictionary and linguistic breakdown sheet for a finished translation.
/// Displays local language detection hypotheses, transliterations, definitions, synonyms,
/// examples, and alternative translations, with Markdown flashcard export.
struct DictionaryBreakdownSheet: View {
    let sourceText: String
    let translation: Translation
    let engineName: String
    let palette: TranslatePalette
    let onDismiss: () -> Void

    @State private var copiedFlashcard = false

    private var detectedCandidates: [DetectedLanguageCandidate] {
        LocalLanguageDetector.rankedCandidates(for: sourceText, limit: 3)
    }

    private var infoRows: [AdditionalInfoRow] {
        AdditionalInfoBuilder.buildRows(for: translation) { code in
            LanguageCatalog.englishName(for: code)
        }
    }

    var body: some View {
        NavigationView {
            ZStack {
                palette.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        headerCard

                        if !detectedCandidates.isEmpty {
                            localDetectionCard
                        }

                        if infoRows.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "book.closed")
                                    .font(.system(size: 38))
                                    .foregroundStyle(palette.onSurfaceVariant)
                                Text("No dictionary definitions available for this translation.")
                                    .font(.subheadline)
                                    .foregroundStyle(palette.onSurfaceVariant)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(28)
                            .background(palette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(infoRows) { row in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(row.category.uppercased())
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(palette.primary)
                                        Text(row.text)
                                            .font(.body)
                                            .foregroundStyle(palette.onBackground)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                                    .background(palette.surfaceElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                            }
                        }

                        Button {
                            let card = AdditionalInfoBuilder.formatAnkiCardMarkdown(
                                sourceText: sourceText,
                                translation: translation
                            )
                            ClipboardHelper.copy(card)
                            copiedFlashcard = true
                        } label: {
                            HStack {
                                Image(systemName: copiedFlashcard ? "checkmark.circle.fill" : "doc.on.doc")
                                Text(copiedFlashcard ? "Copied Flashcard" : "Copy Markdown Flashcard")
                                    .font(.headline)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(palette.primaryContainer)
                            .foregroundStyle(palette.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .accessibilityIdentifier("copy-flashcard-button")
                    }
                    .padding(14)
                }
            }
            .navigationTitle("Translation Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        onDismiss()
                    }
                    .accessibilityIdentifier("dictionary-sheet-done-button")
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            PillBadge(
                text: engineName,
                foreground: palette.primary,
                background: palette.primaryContainer
            )
            Text(sourceText)
                .font(.subheadline)
                .foregroundStyle(palette.onSurfaceVariant)
            Divider().background(palette.divider)
            Text(translation.translatedText)
                .font(.title3.weight(.semibold))
                .foregroundStyle(palette.onBackground)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(palette.divider, lineWidth: 0.6)
        )
    }

    private var localDetectionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ON-DEVICE LANGUAGE DETECTION")
                .font(.caption2.weight(.bold))
                .foregroundStyle(palette.primary)
            ForEach(detectedCandidates, id: \.code) { cand in
                HStack {
                    Text("\(cand.englishName) (\(cand.code))")
                        .font(.subheadline)
                        .foregroundStyle(palette.onBackground)
                    Spacer()
                    Text(String(format: "%.0f%%", cand.confidence * 100))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(palette.onSurfaceVariant)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityIdentifier("local-detection-card")
    }
}

/// Preset instance selector sheet for self-hostable engines.
struct InstancePresetSheet: View {
    let engineName: String
    let palette: TranslatePalette
    let onPick: (EngineInstancePreset) -> Void

    @Environment(\.dismiss) private var dismiss

    private var presets: [EngineInstancePreset] {
        EngineInstancePresetCatalog.presets(for: engineName)
    }

    var body: some View {
        NavigationView {
            ZStack {
                palette.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if presets.isEmpty {
                            Text("No preset instances available for \(engineName).")
                                .foregroundStyle(palette.onSurfaceVariant)
                                .padding(16)
                        } else {
                            ForEach(presets) { preset in
                                Button {
                                    onPick(preset)
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text(preset.name)
                                                .font(.body.weight(.semibold))
                                                .foregroundStyle(palette.onBackground)
                                            if preset.isOfficialDefault {
                                                PillBadge(
                                                    text: "Official",
                                                    foreground: palette.primary,
                                                    background: palette.primaryContainer
                                                )
                                            }
                                            Spacer()
                                        }
                                        Text(preset.url)
                                            .font(.caption.monospaced())
                                            .foregroundStyle(palette.primary)
                                        Text(preset.notes)
                                            .font(.caption)
                                            .foregroundStyle(palette.onSurfaceVariant)
                                    }
                                    .padding(14)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(palette.surfaceElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("instance-preset-\(preset.url)")
                            }
                        }
                    }
                    .padding(14)
                }
            }
            .navigationTitle("Instance Presets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }
}

/// Voice / speech input sheet powered by native Apple Speech framework.
@MainActor
struct VoiceInputSheet: View {
    let palette: TranslatePalette
    let onTranscript: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @StateObject private var controller = VoiceInputController()

    var body: some View {
        NavigationView {
            ZStack {
                palette.background.ignoresSafeArea()
                VStack(spacing: 20) {
                    Spacer()

                    Image(systemName: controller.isRecording ? "mic.circle.fill" : "mic.circle")
                        .font(.system(size: 78))
                        .foregroundStyle(controller.isRecording ? palette.error : palette.primary)
                        .scaleEffect(controller.isRecording ? 1.08 : 1.0)
                        .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: controller.isRecording)

                    Text(controller.transcript.isEmpty ? "Tap Start and speak text to translate" : controller.transcript)
                        .font(.title3)
                        .foregroundStyle(palette.onBackground)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .accessibilityIdentifier("voice-transcript-label")

                    if let err = controller.errorMessage {
                        Text(err)
                            .font(.footnote)
                            .foregroundStyle(palette.error)
                            .padding(.horizontal, 24)
                    }

                    Spacer()

                    HStack(spacing: 16) {
                        Button {
                            if controller.isRecording {
                                controller.stop()
                            } else {
                                Task { await controller.start() }
                            }
                        } label: {
                            Label(controller.isRecording ? "Stop" : "Start Listening", systemImage: controller.isRecording ? "stop.fill" : "waveform")
                                .font(.headline)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                                .background(controller.isRecording ? palette.error : palette.primary)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        .accessibilityIdentifier("voice-toggle-button")

                        if !controller.transcript.isEmpty {
                            Button {
                                onTranscript(controller.transcript)
                                controller.stop()
                                dismiss()
                            } label: {
                                Text("Use Text")
                                    .font(.headline)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 12)
                                    .background(palette.primaryContainer)
                                    .foregroundStyle(palette.primary)
                                    .clipShape(Capsule())
                            }
                            .accessibilityIdentifier("voice-use-text-button")
                        }
                    }
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Voice Input")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        controller.stop()
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }
}

@MainActor
final class VoiceInputController: ObservableObject {
    private let service = SpeechRecognizerService()
    @Published var isRecording = false
    @Published var transcript = ""
    @Published var errorMessage: String?
    private var streamTask: Task<Void, Never>?

    func start() async {
        errorMessage = nil
        let authorized = await service.requestAuthorization()
        guard authorized else {
            errorMessage = "Speech recognition permission was denied."
            return
        }
        do {
            isRecording = true
            let stream = try await service.startRecognition()
            streamTask = Task { [weak self] in
                do {
                    for try await partial in stream {
                        guard let self else { return }
                        self.transcript = partial
                    }
                } catch {
                    self?.errorMessage = error.localizedDescription
                }
                self?.isRecording = false
            }
        } catch {
            isRecording = false
            errorMessage = error.localizedDescription
        }
    }

    func stop() {
        isRecording = false
        service.stopRecognition()
        streamTask?.cancel()
        streamTask = nil
    }
}
