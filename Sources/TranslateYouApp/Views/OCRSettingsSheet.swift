// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import UIKit
import TranslateYouCore

/// Image Translation OCR Language Settings screen ported from upstream `TessSettings.kt` + `TessSettingsRow.kt`.
@MainActor
struct OCRSettingsSheet: View {
    @StateObject private var viewModel: OCRViewModel
    let palette: TranslatePalette

    @Environment(\.dismiss) private var dismiss

    init(preferences: PreferencesStore, palette: TranslatePalette) {
        _viewModel = StateObject(wrappedValue: OCRViewModel(preferences: preferences))
        self.palette = palette
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(palette.onSurfaceVariant)
                    TextField("Search", text: $viewModel.searchQuery)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .accessibilityIdentifier("ocr-language-search-field")
                    if !viewModel.searchQuery.isEmpty {
                        Button {
                            viewModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                    }
                }
                .padding(10)
                .background(palette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                List {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Translate You uses Apple Vision on-device optical character recognition (OCR) to extract text from images. You can optionally restrict recognition to a preferred source language or leave it set to Auto for multilingual detection.")
                                .font(.caption)
                                .foregroundStyle(palette.onSurfaceVariant)
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(palette.surfaceElevated)
                    }

                    Section(header: Text("PREFERRED OCR LANGUAGE").foregroundStyle(palette.primary)) {
                        Button {
                            viewModel.selectPreferredSource("")
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Auto (All Supported Languages)")
                                        .foregroundStyle(palette.onBackground)
                                    Text("Automatically detect script/language")
                                        .font(.caption)
                                        .foregroundStyle(palette.onSurfaceVariant)
                                }
                                Spacer()
                                if viewModel.selectedOCRSourceCode.isEmpty {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(palette.primary)
                                }
                            }
                        }
                        .accessibilityIdentifier("ocr-language-auto-row")
                        .listRowBackground(palette.surfaceElevated)
                    }

                    Section(header: Text("ALL OCR LANGUAGES").foregroundStyle(palette.primary)) {
                        ForEach(viewModel.filteredLanguages) { pack in
                            Button {
                                viewModel.selectPreferredSource(pack.code)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pack.name)
                                            .foregroundStyle(palette.onBackground)
                                        Text("\(pack.code) • On-device Vision")
                                            .font(.caption)
                                            .foregroundStyle(palette.onSurfaceVariant)
                                    }
                                    Spacer()
                                    Text(TextFormatting.formatBytes(pack.approximateSizeBytes))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(palette.onSurfaceVariant)
                                    if viewModel.selectedOCRSourceCode == pack.code {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(palette.primary)
                                    }
                                }
                            }
                            .accessibilityIdentifier("ocr-language-row-\(pack.name)")
                            .listRowBackground(palette.surfaceElevated)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Translation from Image")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Okay") {
                        dismiss()
                    }
                    .accessibilityIdentifier("ocr-settings-done-button")
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }
}

/// Image crop dialog matching upstream `ImageCropDialog.kt`.
/// Allows selecting a sub-region of the picked photo before running Vision OCR.
struct ImageCropView: View {
    let image: UIImage
    let palette: TranslatePalette
    let onCropped: (UIImage) -> Void
    let onCancel: () -> Void

    @State private var normalizedRect: CGRect = CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8)

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 16) {
                    GeometryReader { geo in
                        let imageFrame = aspectFitRect(imageSize: image.size, containerSize: geo.size)
                        ZStack(alignment: .topLeading) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(width: geo.size.width, height: geo.size.height)

                            let cropRect = CGRect(
                                x: imageFrame.minX + normalizedRect.minX * imageFrame.width,
                                y: imageFrame.minY + normalizedRect.minY * imageFrame.height,
                                width: normalizedRect.width * imageFrame.width,
                                height: normalizedRect.height * imageFrame.height
                            )

                            Rectangle()
                                .stroke(palette.primary, lineWidth: 2.5)
                                .frame(width: cropRect.width, height: cropRect.height)
                                .position(x: cropRect.midX, y: cropRect.midY)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: 340)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.horizontal, 14)

                    VStack(spacing: 8) {
                        HStack {
                            Text("Crop Area Width")
                                .font(.caption)
                                .foregroundStyle(.white)
                            Slider(value: Binding(
                                get: { Double(normalizedRect.width) },
                                set: { newValue in
                                    let clamped = min(max(newValue, 0.2), 1.0)
                                    let maxX = 1.0 - clamped
                                    normalizedRect = CGRect(
                                        x: min(normalizedRect.minX, maxX),
                                        y: normalizedRect.minY,
                                        width: clamped,
                                        height: normalizedRect.height
                                    )
                                }
                            ), in: 0.2...1.0)
                        }
                        HStack {
                            Text("Crop Area Height")
                                .font(.caption)
                                .foregroundStyle(.white)
                            Slider(value: Binding(
                                get: { Double(normalizedRect.height) },
                                set: { newValue in
                                    let clamped = min(max(newValue, 0.2), 1.0)
                                    let maxY = 1.0 - clamped
                                    normalizedRect = CGRect(
                                        x: normalizedRect.minX,
                                        y: min(normalizedRect.minY, maxY),
                                        width: normalizedRect.width,
                                        height: clamped
                                    )
                                }
                            ), in: 0.2...1.0)
                        }
                    }
                    .padding(.horizontal, 18)

                    Spacer()
                }
                .padding(.top, 8)
            }
            .navigationTitle("Crop Image")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { onCancel() }
                        .accessibilityIdentifier("crop-cancel-button")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Recognize Text") {
                        if let cropped = cropImage(image, normalizedRect: normalizedRect) {
                            onCropped(cropped)
                        } else {
                            onCropped(image)
                        }
                    }
                    .accessibilityIdentifier("crop-confirm-button")
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func aspectFitRect(imageSize: CGSize, containerSize: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0,
              containerSize.width > 0, containerSize.height > 0 else {
            return CGRect(origin: .zero, size: containerSize)
        }
        let widthRatio = containerSize.width / imageSize.width
        let heightRatio = containerSize.height / imageSize.height
        let scale = min(widthRatio, heightRatio)
        let w = imageSize.width * scale
        let h = imageSize.height * scale
        let x = (containerSize.width - w) / 2.0
        let y = (containerSize.height - h) / 2.0
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private func cropImage(_ source: UIImage, normalizedRect: CGRect) -> UIImage? {
        guard let cgImage = source.cgImage else { return nil }
        let w = CGFloat(cgImage.width)
        let h = CGFloat(cgImage.height)
        let rect = CGRect(
            x: normalizedRect.minX * w,
            y: normalizedRect.minY * h,
            width: normalizedRect.width * w,
            height: normalizedRect.height * h
        ).integral
        guard rect.width > 1, rect.height > 1, let croppedCG = cgImage.cropping(to: rect) else {
            return nil
        }
        return UIImage(cgImage: croppedCG, scale: source.scale, orientation: source.imageOrientation)
    }
}
