// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import TranslateYouCore

/// Displays recognized and translated OCR text components from an image.
/// Ports upstream `TessAnnotatedImageViewer.kt`.
struct ImageOCRPreviewSheet: View {
    let result: AnnotatedImageResult
    let isLoading: Bool
    let palette: TranslatePalette
    let onConfirm: (String) -> Void
    let onDismiss: () -> Void

    var body: some View {
        NavigationView {
            ZStack {
                palette.background.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 12) {
                    Text("Translation from Image")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(palette.onBackground)

                    if isLoading {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Translating recognized text...")
                                .font(.subheadline)
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                        .padding(.vertical, 6)
                    }

                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(result.components) { comp in
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(comp.text)
                                        .font(.body)
                                        .foregroundStyle(palette.onBackground)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(palette.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                    }
                    .accessibilityIdentifier("ocr-components-list")

                    Button {
                        onConfirm(result.fullText)
                    } label: {
                        Text("Use Recognized Text")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(palette.primary)
                            .foregroundStyle(palette.onPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .accessibilityIdentifier("ocr-use-text-button")
                }
                .padding(16)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        onDismiss()
                    }
                    .accessibilityIdentifier("ocr-close-button")
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }
}
