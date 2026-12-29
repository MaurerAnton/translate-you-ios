// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import TranslateYouCore

/// Full Settings screen ported from upstream `SettingsScreen.kt` + `EnginePref.kt`.
struct SettingsScreen: View {
    @ObservedObject var viewModel: SettingsViewModel
    let palette: TranslatePalette
    let onOpenAbout: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var editingInstanceUrl: String = ""
    @State private var editingApiKey: String = ""
    @State private var showThemeSheet = false
    @State private var showAccentSheet = false
    @State private var showSimEnginesSheet = false
    @State private var showAppLanguageSheet = false
    @State private var showCharLimitSheet = false
    @State private var showModelSheet = false
    @State private var showOCRSettingsSheet = false
    @State private var showEngineCapabilitiesSheet = false
    @State private var showInstancePresetsSheet = false

    private let charLimitOptions = ["None", "50", "100", "150", "200", "300", "400", "500", "1000", "2000", "3000", "5000"]

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        // MARK: Translation Engine section
                        SettingsCategoryHeader(title: "Translation engine", palette: palette)
                        SectionCard(palette: palette) {
                            PreferenceRow(
                                title: "Translate with",
                                summary: "Selected engine: \(viewModel.selectedEngineName)",
                                palette: palette,
                                action: { showEngineSheet = true }
                            ) {
                                PillBadge(
                                    text: viewModel.selectedEngineName,
                                    foreground: palette.primary,
                                    background: palette.primaryContainer
                                )
                            }
                            .accessibilityIdentifier("selected-engine-row")

                            Divider().background(palette.divider)

                            PreferenceRow(
                                title: "Engine capability overview",
                                summary: "Inspect all 19 engines, categories, audio TTS, and custom instance support",
                                palette: palette,
                                action: { showEngineCapabilitiesSheet = true }
                            ) {
                                Image(systemName: "list.bullet.rectangle")
                                    .foregroundStyle(palette.primary)
                            }
                            .accessibilityIdentifier("engine-capabilities-row")

                            Divider().background(palette.divider)

                            engineConfigSection(for: viewModel.selectedEngine)
                        }

                        // MARK: General section
                        SettingsCategoryHeader(title: "General", palette: palette)
                        SectionCard(palette: palette) {
                            PreferenceRow(
                                title: "App language",
                                summary: currentAppLanguageName,
                                palette: palette,
                                action: { showAppLanguageSheet = true }
                            ) {
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(palette.onSurfaceVariant)
                            }
                            .accessibilityIdentifier("app-language-row")

                            Divider().background(palette.divider)

                            PreferenceRow(
                                title: "Translation from Image",
                                summary: "Configure on-device OCR and preferred recognition language",
                                palette: palette,
                                action: { showOCRSettingsSheet = true }
                            ) {
                                Image(systemName: "photo.badge.magnifyingglass")
                                    .foregroundStyle(palette.primary)
                            }
                            .accessibilityIdentifier("ocr-settings-row")
                        }

                        // MARK: History section
                        SettingsCategoryHeader(title: "History", palette: palette)
                        SectionCard(palette: palette) {
                            SwitchPreferenceRow(
                                title: "History enabled",
                                summary: "Keep track of the last translated texts",
                                isOn: Binding(
                                    get: { viewModel.historyEnabled },
                                    set: { viewModel.updateHistoryEnabled($0) }
                                ),
                                palette: palette,
                                accessibilityId: "history-enabled-toggle"
                            )
                            Divider().background(palette.divider)
                            SwitchPreferenceRow(
                                title: "Compact history",
                                summary: "Only show the first 3 text lines per default in the history",
                                isOn: Binding(
                                    get: { viewModel.compactHistory },
                                    set: { viewModel.updateCompactHistory($0) }
                                ),
                                palette: palette,
                                accessibilityId: "compact-history-toggle"
                            )
                            Divider().background(palette.divider)
                            SwitchPreferenceRow(
                                title: "Skip similar entries",
                                summary: "Store only unique entries in the history, based on insertion and languages.",
                                isOn: Binding(
                                    get: { viewModel.skipSimilarHistory },
                                    set: { viewModel.updateSkipSimilarHistory($0) }
                                ),
                                palette: palette,
                                accessibilityId: "skip-similar-toggle"
                            )
                        }

                        // MARK: Translation section
                        SettingsCategoryHeader(title: "Translation", palette: palette)
                        SectionCard(palette: palette) {
                            SwitchPreferenceRow(
                                title: "Translate automatically",
                                summary: "Request a translation automatically after a certain delay.",
                                isOn: Binding(
                                    get: { viewModel.translateAutomatically },
                                    set: { viewModel.updateTranslateAutomatically($0) }
                                ),
                                palette: palette,
                                accessibilityId: "auto-translate-toggle"
                            )

                            if viewModel.translateAutomatically {
                                Divider().background(palette.divider)
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text("Translation delay")
                                            .font(.body)
                                            .foregroundStyle(palette.onBackground)
                                        Spacer()
                                        Text("\(Int(viewModel.fetchDelay)) ms")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(palette.primary)
                                    }
                                    Text("The delay between inserting text and fetching the translation")
                                        .font(.caption)
                                        .foregroundStyle(palette.onSurfaceVariant)
                                    Slider(
                                        value: Binding(
                                            get: { viewModel.fetchDelay },
                                            set: { viewModel.updateFetchDelay($0) }
                                        ),
                                        in: 100...2000,
                                        step: 100
                                    )
                                    .tint(palette.primary)
                                    .accessibilityIdentifier("fetch-delay-slider")
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                            }

                            Divider().background(palette.divider)

                            SwitchPreferenceRow(
                                title: "Additional information",
                                summary: "Show additional translation information if available.",
                                isOn: Binding(
                                    get: { viewModel.showAdditionalInfo },
                                    set: { viewModel.updateShowAdditionalInfo($0) }
                                ),
                                palette: palette,
                                accessibilityId: "show-additional-info-toggle"
                            )
                        }

                        // MARK: Simultaneous translation section
                        SettingsCategoryHeader(title: "Simultaneous translation", palette: palette)
                        SectionCard(palette: palette) {
                            SwitchPreferenceRow(
                                title: "Simultaneous translation",
                                summary: "Fetch results from multiple engines at the same time.",
                                isOn: Binding(
                                    get: { viewModel.simultaneousTranslation },
                                    set: { viewModel.updateSimultaneousTranslation($0) }
                                ),
                                palette: palette,
                                accessibilityId: "simultaneous-translation-toggle"
                            )

                            if viewModel.simultaneousTranslation {
                                Divider().background(palette.divider)
                                PreferenceRow(
                                    title: "Enabled engines",
                                    summary: "Engines to use for the simultaneous translation.",
                                    palette: palette,
                                    action: { showSimEnginesSheet = true }
                                ) {
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(palette.onSurfaceVariant)
                                }
                                .accessibilityIdentifier("enabled-sim-engines-row")
                            }

                            Divider().background(palette.divider)

                            PreferenceRow(
                                title: "Character warning limit",
                                summary: "Warn when the translated text exceeds the maximum length.",
                                palette: palette,
                                action: { showCharLimitSheet = true }
                            ) {
                                Text(charLimitDisplayLabel)
                                    .font(.subheadline)
                                    .foregroundStyle(palette.primary)
                            }
                            .accessibilityIdentifier("char-warning-limit-row")
                        }

                        // MARK: Appearance & About shortcuts
                        SettingsCategoryHeader(title: "Appearance & About", palette: palette)
                        SectionCard(palette: palette) {
                            PreferenceRow(
                                title: "Theme",
                                summary: viewModel.themeMode.title,
                                palette: palette,
                                action: { showThemeSheet = true }
                            ) {
                                Image(systemName: "circle.lefthalf.filled")
                                    .foregroundStyle(palette.primary)
                            }
                            .accessibilityIdentifier("theme-mode-row")

                            Divider().background(palette.divider)

                            PreferenceRow(
                                title: "Accent color",
                                summary: viewModel.accentColorHex ?? defaultAccentHex,
                                palette: palette,
                                action: { showAccentSheet = true }
                            ) {
                                Circle()
                                    .fill(Color(hex: viewModel.accentColorHex ?? defaultAccentHex) ?? palette.primary)
                                    .frame(width: 22, height: 22)
                            }
                            .accessibilityIdentifier("accent-color-row")

                            Divider().background(palette.divider)

                            PreferenceRow(
                                title: "About",
                                summary: "Version, author, license, and privacy policy",
                                palette: palette,
                                action: onOpenAbout
                            ) {
                                Image(systemName: "info.circle")
                                    .foregroundStyle(palette.primary)
                            }
                            .accessibilityIdentifier("settings-about-row")
                        }
                    }
                    .padding(.bottom, 28)
                }
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            loadEngineFields()
        }
        .onChange(of: viewModel.selectedEngineName) { _ in
            loadEngineFields()
        }
        .sheet(isPresented: $showEngineSheet) {
            enginePickerSheet
        }
        .sheet(isPresented: $showThemeSheet) {
            themePickerSheet
        }
        .sheet(isPresented: $showAccentSheet) {
            accentPickerSheet
        }
        .sheet(isPresented: $showSimEnginesSheet) {
            simEnginesSheet
        }
        .sheet(isPresented: $showAppLanguageSheet) {
            appLanguageSheet
        }
        .sheet(isPresented: $showCharLimitSheet) {
            charLimitSheet
        }
        .sheet(isPresented: $showModelSheet) {
            modelPickerSheet
        }
        .sheet(isPresented: $showOCRSettingsSheet) {
            OCRSettingsSheet(preferences: viewModel.preferences, palette: palette)
        }
        .sheet(isPresented: $showEngineCapabilitiesSheet) {
            EngineCapabilitiesSheet(
                engines: viewModel.engines,
                selectedEngineName: viewModel.selectedEngineName,
                palette: palette,
                onSelect: { name in
                    viewModel.selectEngine(name)
                    loadEngineFields()
                }
            )
        }
        .sheet(isPresented: $showInstancePresetsSheet) {
            InstancePresetSheet(
                engineName: viewModel.selectedEngineName,
                palette: palette,
                onPick: { preset in
                    editingInstanceUrl = preset.url
                    _ = viewModel.saveInstanceUrl(preset.url, for: viewModel.selectedEngineName)
                }
            )
        }
    }

    private var currentAppLanguageName: String {
        AppLanguageCatalog.options.first(where: { $0.code == viewModel.appLanguage })?.name ?? "System"
    }

    private var charLimitDisplayLabel: String {
        viewModel.charCounterLimit.isEmpty ? "None" : viewModel.charCounterLimit
    }

    private func loadEngineFields() {
        editingInstanceUrl = viewModel.instanceUrl(for: viewModel.selectedEngineName)
        editingApiKey = viewModel.apiKey(for: viewModel.selectedEngineName)
    }

    // MARK: - Top Bar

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
            .accessibilityIdentifier("settings-back-button")

            Text("Settings")
                .font(.title3.weight(.bold))
                .foregroundStyle(palette.onBackground)
                .accessibilityIdentifier("settings-title-label")

            Spacer()

            Button {
                showAccentSheet = true
            } label: {
                Image(systemName: "paintpalette")
                    .font(.system(size: 18))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Accent color")
            .accessibilityIdentifier("settings-accent-button")

            Button {
                showThemeSheet = true
            } label: {
                Image(systemName: "moon.circle")
                    .font(.system(size: 18))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Select Theme")
            .accessibilityIdentifier("settings-theme-button")
        }
        .foregroundStyle(palette.onBackground)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(palette.surface)
    }

    // MARK: - Selected Engine Config Row

    @ViewBuilder
    private func engineConfigSection(for engine: TranslationEngine) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if engine.urlModifiable {
                EditPreferenceRow(
                    title: "Instance",
                    placeholder: engine.defaultUrl,
                    text: $editingInstanceUrl,
                    palette: palette,
                    accessibilityId: "engine-instance-url-field"
                )
                Button {
                    _ = viewModel.saveInstanceUrl(editingInstanceUrl, for: engine.name)
                } label: {
                    Text("Save instance URL")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(palette.primaryContainer)
                        .foregroundStyle(palette.primary)
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
                .accessibilityIdentifier("save-instance-url-button")

                if EngineInstancePresetCatalog.hasPresets(for: engine.name) {
                    Button {
                        showInstancePresetsSheet = true
                    } label: {
                        Text("Choose from Instance Presets")
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(palette.surface)
                            .foregroundStyle(palette.primary)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(palette.divider, lineWidth: 0.8))
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 6)
                    .accessibilityIdentifier("instance-presets-button")
                }
            }

            if engine.apiKeyState != .disabled {
                let suffix: String = {
                    switch engine.apiKeyState {
                    case .required: return " (Required)"
                    case .optional: return " (Optional)"
                    case .disabled: return ""
                    }
                }()
                EditPreferenceRow(
                    title: "API key\(suffix)",
                    placeholder: "Enter API key",
                    text: $editingApiKey,
                    isSecure: true,
                    palette: palette,
                    accessibilityId: "engine-api-key-field"
                )
                Button {
                    viewModel.saveApiKey(editingApiKey, for: engine.name)
                } label: {
                    Text("Save API key")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(palette.primaryContainer)
                        .foregroundStyle(palette.primary)
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
                .accessibilityIdentifier("save-api-key-button")
            }

            if !engine.supportedModels.isEmpty {
                Divider().background(palette.divider)
                PreferenceRow(
                    title: "Translation API",
                    summary: "Selected model: \(engine.effectiveModel)",
                    palette: palette,
                    action: { showModelSheet = true }
                ) {
                    Image(systemName: "chevron.right")
                        .foregroundStyle(palette.onSurfaceVariant)
                }
                .accessibilityIdentifier("engine-model-row")
            }
        }
    }

    // MARK: - Sheets

    private var enginePickerSheet: some View {
        NavigationView {
            List {
                ForEach(viewModel.engines, id: \.name) { engine in
                    Button {
                        viewModel.selectEngine(engine.name)
                        loadEngineFields()
                        showEngineSheet = false
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(engine.name)
                                    .foregroundStyle(palette.onBackground)
                                Text(engine.defaultUrl)
                                    .font(.caption)
                                    .foregroundStyle(palette.onSurfaceVariant)
                            }
                            Spacer()
                            if viewModel.selectedEngineName == engine.name {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(palette.primary)
                            }
                        }
                    }
                    .accessibilityIdentifier("engine-option-\(engine.name)")
                    .listRowBackground(palette.surfaceElevated)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Translation engine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { showEngineSheet = false }
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }

    private var modelPickerSheet: some View {
        let models = viewModel.selectedEngine.supportedModels
        return NavigationView {
            List {
                ForEach(models, id: \.self) { model in
                    Button {
                        viewModel.saveSelectedModel(model, for: viewModel.selectedEngineName)
                        showModelSheet = false
                    } label: {
                        HStack {
                            Text(model.replacingOccurrences(of: "_", with: " ").capitalized)
                                .foregroundStyle(palette.onBackground)
                            Spacer()
                            if viewModel.selectedModel(for: viewModel.selectedEngineName) == model {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(palette.primary)
                            }
                        }
                    }
                    .accessibilityIdentifier("model-option-\(model)")
                    .listRowBackground(palette.surfaceElevated)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Translation API")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { showModelSheet = false }
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }

    private var themePickerSheet: some View {
        NavigationView {
            List {
                ForEach(ThemeMode.allCases) { mode in
                    Button {
                        viewModel.updateThemeMode(mode)
                        showThemeSheet = false
                    } label: {
                        HStack {
                            Text(mode.title)
                                .foregroundStyle(palette.onBackground)
                            Spacer()
                            if viewModel.themeMode == mode {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(palette.primary)
                            }
                        }
                    }
                    .accessibilityIdentifier("theme-option-\(mode.rawValue)")
                    .listRowBackground(palette.surfaceElevated)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Select Theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { showThemeSheet = false }
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }

    private var accentPickerSheet: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Preset Accent Colors")
                        .font(.headline)
                        .foregroundStyle(palette.onBackground)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 76))], spacing: 14) {
                        Button {
                            viewModel.updateAccentColorHex(nil)
                            showAccentSheet = false
                        } label: {
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(palette.primary)
                                    .frame(width: 36, height: 36)
                                    .overlay(
                                        Circle().stroke(palette.onBackground, lineWidth: viewModel.accentColorHex == nil ? 2 : 0)
                                    )
                                Text("Default")
                                    .font(.caption)
                                    .foregroundStyle(palette.onBackground)
                            }
                        }
                        .accessibilityIdentifier("accent-preset-default")

                        ForEach(AccentPreset.presets) { preset in
                            Button {
                                viewModel.updateAccentColorHex(preset.hex)
                                showAccentSheet = false
                            } label: {
                                VStack(spacing: 6) {
                                    Circle()
                                        .fill(Color(hex: preset.hex) ?? palette.primary)
                                        .frame(width: 36, height: 36)
                                        .overlay(
                                            Circle().stroke(
                                                palette.onBackground,
                                                lineWidth: viewModel.accentColorHex == preset.hex ? 2.5 : 0
                                            )
                                        )
                                    Text(preset.name)
                                        .font(.caption)
                                        .foregroundStyle(palette.onBackground)
                                }
                            }
                            .accessibilityIdentifier("accent-preset-\(preset.hex)")
                        }
                    }
                }
                .padding(16)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Accent color")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { showAccentSheet = false }
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }

    private var simEnginesSheet: some View {
        NavigationView {
            List {
                ForEach(viewModel.engines, id: \.name) { engine in
                    Toggle(isOn: Binding(
                        get: { viewModel.simultaneousEngineFlags[engine.name] ?? false },
                        set: { viewModel.setSimultaneousEnabled($0, for: engine.name) }
                    )) {
                        Text(engine.name)
                            .foregroundStyle(palette.onBackground)
                    }
                    .tint(palette.primary)
                    .accessibilityIdentifier("sim-engine-toggle-\(engine.name)")
                    .listRowBackground(palette.surfaceElevated)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Enabled engines")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { showSimEnginesSheet = false }
                        .accessibilityIdentifier("sim-engines-done-button")
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }

    private var appLanguageSheet: some View {
        NavigationView {
            List {
                ForEach(AppLanguageCatalog.options) { option in
                    Button {
                        viewModel.updateAppLanguage(option.code)
                        showAppLanguageSheet = false
                    } label: {
                        HStack {
                            Text(option.name)
                                .foregroundStyle(palette.onBackground)
                            Spacer()
                            if viewModel.appLanguage == option.code {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(palette.primary)
                            }
                        }
                    }
                    .accessibilityIdentifier("app-language-option-\(option.code.isEmpty ? "system" : option.code)")
                    .listRowBackground(palette.surfaceElevated)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("App language")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { showAppLanguageSheet = false }
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }

    private var charLimitSheet: some View {
        NavigationView {
            List {
                ForEach(charLimitOptions, id: \.self) { item in
                    let rawValue = item == "None" ? "" : item
                    Button {
                        viewModel.updateCharCounterLimit(rawValue)
                        showCharLimitSheet = false
                    } label: {
                        HStack {
                            Text(item)
                                .foregroundStyle(palette.onBackground)
                            Spacer()
                            if viewModel.charCounterLimit == rawValue {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(palette.primary)
                            }
                        }
                    }
                    .accessibilityIdentifier("char-limit-option-\(item)")
                    .listRowBackground(palette.surfaceElevated)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("Character warning limit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { showCharLimitSheet = false }
                }
            }
        }
        .preferredColorScheme(palette.isDark ? .dark : .light)
    }
}
