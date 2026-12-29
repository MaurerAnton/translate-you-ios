// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import TranslateYouCore

/// Navigation destinations matching upstream `Destination.kt`.
enum AppDestination: Hashable {
    case translation
    case history
    case favorites
    case settings
    case about
}

/// Root navigation host matching upstream `NavigationHost.kt`.
struct RootView: View {
    @ObservedObject var container: AppContainer
    @ObservedObject var translationVM: TranslationViewModel
    @ObservedObject var settingsVM: SettingsViewModel
    @Environment(\.colorScheme) private var systemScheme
    @State private var path: [AppDestination] = []

    init(container: AppContainer) {
        self.container = container
        self.translationVM = container.translationViewModel
        self.settingsVM = container.settingsViewModel
    }

    private var palette: TranslatePalette {
        TranslatePalette.resolve(
            themeMode: settingsVM.themeMode,
            accentHex: settingsVM.accentColorHex ?? defaultAccentHex,
            systemColorScheme: systemScheme
        )
    }

    var body: some View {
        NavigationStack(path: $path) {
            TranslationPage(
                viewModel: translationVM,
                palette: palette,
                navigate: { destination in
                    path.append(destination)
                }
            )
            .navigationDestination(for: AppDestination.self) { destination in
                switch destination {
                case .translation:
                    EmptyView()
                case .history:
                    HistoryScreen(
                        viewModel: HistoryViewModel(store: container.historyStore, itemType: .history),
                        translationViewModel: translationVM,
                        palette: palette,
                        onSelectItem: { item in
                            translationVM.applyHistoryItem(item)
                            path.removeAll()
                        }
                    )
                case .favorites:
                    HistoryScreen(
                        viewModel: HistoryViewModel(store: container.historyStore, itemType: .favorite),
                        translationViewModel: translationVM,
                        palette: palette,
                        onSelectItem: { item in
                            translationVM.applyHistoryItem(item)
                            path.removeAll()
                        }
                    )
                case .settings:
                    SettingsScreen(
                        viewModel: settingsVM,
                        palette: palette,
                        onOpenAbout: { path.append(.about) }
                    )
                case .about:
                    AboutPage(
                        settingsViewModel: settingsVM,
                        palette: palette
                    )
                }
            }
        }
        .onAppear {
            translationVM.refresh()
        }
    }
}
