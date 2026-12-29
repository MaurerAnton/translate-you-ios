// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import TranslateYouCore

@main
struct TranslateYouApp: App {
    @StateObject private var container: AppContainer

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        _container = StateObject(wrappedValue: AppContainer.fromProcessArguments(arguments))
    }

    var body: some Scene {
        WindowGroup {
            RootView(container: container)
                .applyTranslateTheme(
                    themeMode: container.settingsViewModel.themeMode,
                    accentHex: container.settingsViewModel.accentColorHex ?? defaultAccentHex
                )
        }
    }
}
