// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import UIKit
import TranslateYouCore

/// About screen ported from upstream `AboutPage.kt` and `PrivacyPolicyDialog.kt`.
struct AboutPage: View {
    @ObservedObject var settingsViewModel: SettingsViewModel
    let palette: TranslatePalette

    @Environment(\.dismiss) private var dismiss
    @State private var showPrivacySheet = false
    @State private var copiedLicenseNotice = false

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                ScrollView {
                    VStack(spacing: 22) {
                        VStack(spacing: 12) {
                            Image(systemName: "character.bubble.fill")
                                .font(.system(size: 82))
                                .foregroundStyle(palette.primary)
                                .frame(width: 132, height: 132)
                                .background(palette.primaryContainer)
                                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                                .accessibilityIdentifier("about-app-icon")

                            HStack(spacing: 8) {
                                Text("Translate You")
                                    .font(.largeTitle.weight(.bold))
                                    .foregroundStyle(palette.onBackground)
                                    .accessibilityIdentifier("about-app-name")
                                PillBadge(
                                    text: "1.0.0",
                                    foreground: palette.tertiary,
                                    background: palette.tertiaryContainer
                                )
                            }

                            Text("Privacy-focused translator with 19 open-source and web engines.")
                                .font(.subheadline)
                                .foregroundStyle(palette.onSurfaceVariant)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }
                        .padding(.top, 24)

                        SectionCard(palette: palette) {
                            linkRow(
                                title: "GitHub (Upstream)",
                                subtitle: AboutLinks.github,
                                icon: "chevron.left.forwardslash.chevron.right",
                                urlString: AboutLinks.github,
                                id: "about-github-button"
                            )
                            Divider().background(palette.divider)
                            linkRow(
                                title: "Author (You Apps)",
                                subtitle: AboutLinks.author,
                                icon: "person.circle",
                                urlString: AboutLinks.author,
                                id: "about-author-button"
                            )
                            Divider().background(palette.divider)
                            linkRow(
                                title: "Privacy Policy",
                                subtitle: "View offline privacy policy",
                                icon: "lock.shield",
                                urlString: nil,
                                id: "about-privacy-button"
                            ) {
                                showPrivacySheet = true
                            }
                            Divider().background(palette.divider)
                            linkRow(
                                title: "License",
                                subtitle: "GNU General Public License v3.0 (GPL-3.0-only)",
                                icon: "doc.text",
                                urlString: AboutLinks.gnu,
                                id: "about-license-button"
                            )
                        }

                        SectionCard(palette: palette) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Open Source Credits")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.onBackground)
                                Text("Native iOS port of You Apps / Translate You (commit 5edfcf2), licensed under GPL-3.0-only. Icon design by M00NJ. On-device OCR powered by Apple Vision.")
                                    .font(.caption)
                                    .foregroundStyle(palette.onSurfaceVariant)
                            }
                            .padding(16)
                        }
                    }
                    .padding(.bottom, 30)
                }
            }
        }
        .navigationBarHidden(true)
        .sheet(isPresented: $showPrivacySheet) {
            privacyPolicySheet
        }
    }

    private var topBar: some View {
        HStack(spacing: 6) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Back")
            .accessibilityIdentifier("about-back-button")

            Text("About")
                .font(.title3.weight(.bold))
                .foregroundStyle(palette.onBackground)
                .accessibilityIdentifier("about-title-label")

            Spacer()
        }
        .foregroundStyle(palette.onBackground)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(palette.surface)
    }

    @ViewBuilder
    private func linkRow(
        title: String,
        subtitle: String,
        icon: String,
        urlString: String?,
        id: String,
        onTap: (() -> Void)? = nil
    ) -> some View {
        if let onTap {
            Button(action: onTap) {
                rowContent(title: title, subtitle: subtitle, icon: icon)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(id)
        } else if let urlString, let url = URL(string: urlString) {
            Link(destination: url) {
                rowContent(title: title, subtitle: subtitle, icon: icon)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(id)
        }
    }

    private func rowContent(title: String, subtitle: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundStyle(palette.primary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(palette.onBackground)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(palette.onSurfaceVariant)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "arrow.up.right")
                .font(.caption)
                .foregroundStyle(palette.onSurfaceVariant)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private var privacyPolicySheet: some View {
        NavigationView {
            ScrollView {
                Text(PrivacyPolicyText.content)
                    .font(.body)
                    .foregroundStyle(palette.onBackground)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("privacy-policy-text")
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Privacy Policy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Copy") {
                        UIPasteboard.general.string = PrivacyPolicyText.content
                        copiedLicenseNotice = true
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Okay") {
                        showPrivacySheet = false
                    }
                    .accessibilityIdentifier("privacy-policy-close-button")
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }
}
