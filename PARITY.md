# Translate You iOS Port — Upstream Parity Matrix

<!-- SPDX-License-Identifier: GPL-3.0-only -->

Upstream Project: `you-apps/TranslateYou`
Upstream Commit: `5edfcf2cca9dbcd0f373be130bae37e015a970d6` (`5edfcf2`)
Upstream License: `GPL-3.0-only`
Target License: `GPL-3.0-only`

---

## 1. Translation Engines Parity (19 / 19 upstream engines)

Every engine from upstream `net.youapps.translation_engines.TranslationEngines.getAllEngines` is implemented behind `TranslationEngine` (`Sources/TranslateYouCore/Engines/TranslationEngine.swift`) with injectable `URLSession` transport (`EngineTransport`) for unit testing and offline mock mode (`MockTranslationEngine`).

| # | Upstream Engine Class | Upstream `name` | Swift Counterpart | Default URL | Custom URL | API Key | Models | Audio | Lang Detect | Rich Info |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | `MhEngine` | Mozhi | `MozhiEngine` | `https://mozhi.aryak.me/` | Yes | Disabled | 8 models | Yes | Yes | Definitions, examples, synonyms, transliteration, detected |
| 2 | `LTEngine` | LibreTranslate | `LibreTranslateEngine` | `https://libretranslate.com/` | Yes | Optional | — | — | Yes | Detected, alternatives |
| 3 | `LVEngine` | Lingva | `LingvaEngine` | `https://lingva.ml/` | Yes | Disabled | — | Yes | Yes | Definitions, examples, similar, pronunciation, detected |
| 4 | `DeeplAuthenticatedFreeApiEngine` | DeepL (Authenticated, free API) | `DeeplAuthenticatedFreeApiEngine` | `https://api-free.deepl.com/` | No | Required | — | — | Yes | Detected |
| 5 | `DeeplAuthenticatedPaidApiEngine` | DeepL (Authenticated, paid API) | `DeeplAuthenticatedPaidApiEngine` | `https://api.deepl.com/` | No | Required | — | — | Yes | Detected |
| 6 | `DeeplBrowserEngine` | DeepL (Browser) | `DeeplBrowserEngine` | `https://oneshot-free.www.deepl.com/` | No | Disabled | — | — | Yes | Detected |
| 7 | `KagiEngine` | Kagi | `KagiEngine` | `https://translate.kagi.com/` | No | Required | 4 models | — | Yes | Definitions, synonyms, examples, detected |
| 8 | `MMEngine` | MyMemory | `MyMemoryEngine` | `https://api.mymemory.translated.net/` | No | Optional | — | — | Yes | Detected |
| 9 | `YandexEngine` | Yandex | `YandexEngine` | `https://translate.yandex.net/` | No | Disabled | — | — | Yes | Detected |
| 10 | `STEngine` | SimplyTranslate | `SimplyTranslateEngine` | `https://simplytranslate.org/` | Yes | Disabled | 3 models | Yes | Yes | Pronunciation, detected |
| 11 | `WmEngine` | MinT | `WikimediaMinTEngine` | `https://translate.wmcloud.org/` | Yes | Disabled | — | — | No | Translation |
| 12 | `GlEngine` | Glosbe | `GlosbeEngine` | `https://translator-api.glosbe.com/` | No | Disabled | — | — | No | Translation |
| 13 | `ApEngine` | Apertium | `ApertiumEngine` | `https://apertium.org/` | No | Disabled | — | — | No | ISO-639-1 <-> ISO-639-3 conversion |
| 14 | `OneRingEngine` | OneRing | `OneRingEngine` | `https://your.instance.domain/` | Yes | Optional | 19 plugins | — | Yes | Translation |
| 15 | `PonsEngine` | Pons | `PonsEngine` | `https://api.pons.com/` | No | Disabled | — | — | Yes | Detected |
| 16 | `LaEngine` | LaraTranslate | `LaraTranslateEngine` | `https://webapi.laratranslate.com/` | No | Disabled | — | — | Yes | Detected |
| 17 | `IcibaEngine` | Iciba | `IcibaEngine` | `https://dictionary.iciba.com/` | No | Disabled | — | — | Yes | MD5 signature auth, detected |
| 18 | `BingEngine` | Bing | `BingEngine` | `https://www.bing.com/` | No | Disabled | — | — | Yes | HTML scrape for tokens/languages |
| 19 | `PapagoEngine` | Papago | `PapagoEngine` | `https://papago.naver.com/` | No | Disabled | — | — | Yes | Main page LANG regex, detected |

### Engine Registry & Capabilities
- Upstream `TranslationEngines.getAllEngines` -> `EngineRegistry.makeAllEngines(settingsProvider:transport:)` in `ScrapingEnginesAndRegistry.swift`.
- Upstream `EngineSettingsProvider` -> `EngineSettingsProvider` protocol implemented by `PreferencesStore`.
- Engine category metadata (Open Source vs Proprietary) and capability badges -> `EngineCapabilitySummary` + `EngineCapabilitiesSheet`.

---

## 2. Database, Models & Storage Parity

| Upstream File | Upstream Concept | Swift Counterpart |
|---|---|---|
| `net/youapps/translation_engines/Language.kt` | `Language(code, name)` | `Language.swift` (`Language` + 165-entry `LanguageCatalog` with English names & ISO-2/ISO-3 maps) |
| `net/youapps/translation_engines/Translation.kt` | `Translation`, `Definition` | `Translation.swift` (`Translation`, `Definition`) |
| `db/obj/HistoryItem.kt` | `HistoryItem`, `HistoryItemType` | `HistoryItem.swift` (`HistoryItem`, `HistoryItemType`) |
| `db/obj/DbLanguage.kt` | `DbLanguage` bookmark entity | `HistoryItem.swift` (`DbLanguage`) |
| `db/dao/HistoryDao.kt` | `getAll`, `existsSimilar`, `insertAll`, `delete`, `deleteAll` | `HistoryStore.swift` (atomic JSON persistence + all CRUD/search/Anki export & import) |
| `db/dao/LanguageBookmarksDao.kt` | Bookmark CRUD | `HistoryStore.swift` (`getAllBookmarks`, `saveBookmark`, `deleteBookmark`, `deleteAllBookmarks`) |
| `const/ThemeMode.kt` | `AUTO`, `LIGHT`, `DARK`, `BLACK` | `ThemeMode.swift` (`ThemeMode`) |
| `const/AboutLinks.kt` | GitHub, Author, Privacy Policy, GNU links | `ThemeMode.swift` (`AboutLinks`, `PrivacyPolicyText`, `AccentPreset`, `AppLanguageCatalog`) |
| `util/Preferences.kt` | SharedPreferences keys + `EnginePreferencesProviderImpl` | `PreferencesStore.swift` (`PreferenceKey`, `PreferencesStore` conforming to `EngineSettingsProvider`) |

---

## 3. Utilities & Native Platform Ports

| Upstream File | Swift Counterpart | Notes |
|---|---|---|
| `util/SpeechHelper.kt` | `SpeechService.swift` | Native `AVSpeechSynthesizer` + `AVAudioPlayer` remote TTS + 10-entry LRU audio cache (`MAX_AUDIO_CACHE_SIZE`) |
| `util/SpeechResultContract.kt` | `SpeechRecognizerService.swift` + `VoiceInputSheet` | Native `SFSpeechRecognizer` + `AVAudioEngine` async stream |
| `util/TessHelper.kt` / `TessModel.kt` / `TessSettings.kt` / `TessAnnotatedImageViewer.kt` / `ImageCropDialog.kt` | `VisionOCRService.swift` + `OCRViewModel.swift` + `OCRSettingsSheet.swift` + `ImageCropView` + `ImageOCRPreviewSheet.swift` | Apple Vision `VNRecognizeTextRequest`, PhotosPicker, crop, component list |
| `ext/FormatHTML.kt`, `ext/Capitalize.kt`, `ext/FormatBytes.kt`, `ext/Clipboard.kt` | `TextFormatting.swift` | HTML cleaning, capitalization, byte formatting, clipboard helper |
| `ui/ShareActivity.kt`, `TranslateTileService.kt` | `TextFormatting.parseSharedInput` + `TranslationPage.onOpenURL` + `SharedIntentBanner` | `translate://translate?text=...&source=...&target=...` URL intent handling |
| `ui/views/AdditionalInfoComponent.kt` | `DictionaryBreakdown.swift` + `DictionaryBreakdownSheet` | Structured info rows + Markdown Anki flashcard generator |
| `RetrofitHelper.kt`, `JsonHelper.kt` | `TranslationEngine.swift` (`EngineTransport`, `EngineHTTPClient`, `MultipartBody`, `FormBody`) | Injectable `URLSession` transport with mock `URLProtocol` support |
| Additional iOS resilience utilities | `LocalLanguageDetector.swift`, `CustomInstanceValidator.swift`, `TranslationCache.swift`, `EngineRouter.swift`, `EngineHealthAndBatchTranslator.swift`, `TranslationBackupManifest.swift` | Offline language detection (`NLLanguageRecognizer`), URL validation, LRU cache, fallback router, document chunker, full JSON backup/restore |

---

## 4. Screens, Components & Settings Parity

| Upstream Screen / Component | SwiftUI View | Key Features Ported |
|---|---|---|
| `TranslationPage.kt` / `TranslationComponent.kt` / `TopBar.kt` | `TranslationPage.swift` | Source editor, placeholder, char limit warning, auto/manual translate, swap languages, copy/share/TTS buttons, error banner, favorite button, clear button, top bar menu, bottom language bar, clipboard paste, photo picker, voice input, simultaneous engine results cards |
| `LanguageSelector.kt` / `LanguageSelectionComponent.kt` | `LanguageSelectorView.swift` | Fullscreen search, Auto option (when engine supports detection), Favorites/Pinned section, All Languages list, pin/unpin star |
| `HistoryScreen.kt` / `HistoryRow.kt` | `HistoryScreen.swift` | History & Favorites modes, live search filter, compact 3-line mode with detail alert or direct open, swipe-to-delete, clear confirmation, Anki export (`ShareLink`), Anki import sheet |
| `SettingsScreen.kt` / `EnginePref.kt` | `SettingsScreen.swift` | Engine picker, custom Instance URL + preset picker + validation, API key (Required/Optional badges), Model picker, App language, Image Translation OCR settings, History toggles (enabled/compact/skip similar), Translation toggles (auto-translate/delay slider/additional info), Simultaneous translation toggle + enabled engines multi-select + character warning limit, Theme & Accent Color, About link |
| `ThemeModeDialog.kt` / `AccentColorPref.kt` / `Theme.kt` | `TranslateTheme.swift` + sheets in `SettingsScreen.swift` | System/Light/Dark/Black (AMOLED), 9 preset accent colors + default, dynamic palette |
| `AboutPage.kt` / `PrivacyPolicyDialog.kt` | `AboutPage.swift` | App icon, version badge, GitHub/Author/License links, Privacy Policy sheet with copy button, credits |
| `EngineSelectionDialog.kt` / `MultiSelectList.kt` | `SettingsScreen.swift` (`simEnginesSheet`) + `MultiSelectEngineState` | Toggle simultaneous engines per engine |
| `AdditionalInfoComponent.kt` | `TranslationPage.swift` + `DictionaryBreakdownSheet.swift` | Inline additional info + full dictionary sheet with local `NLLanguageRecognizer` confidence + flashcard copy |
| `MultiSelectList` / engine overview | `EngineCapabilitiesSheet.swift` | Grouped Open Source vs Proprietary catalog with capability badges |
| App entry & navigation | `TranslateYouApp.swift`, `RootView.swift` | `AppContainer` composition root, `NavigationStack` routing, `--uitesting-mock-engines` offline launch support |

---

## 5. Test Coverage Parity

| Suite | File | Coverage |
|---|---|---|
| Engine API & Mock Tests | `Tests/TranslateYouTests/EngineAPIAndMockTests.swift` | All 19 engines: request URL/method/headers/body/multipart/form-urlencoded verification, JSON/HTML response decoding, error handling (HTTP 500/503, decoding error, missing API key, empty translation), audio retrieval, language fetching |
| Language & Utilities Tests | `Tests/TranslateYouTests/LanguageAndUtilitiesTests.swift` | ISO normalization, English names, ISO-2/3 maps, formatting, HTML cleaning, share URL parsing, capabilities, multi-select, speech LRU cache |
| Storage & Preferences Tests | `Tests/TranslateYouTests/StorageAndPreferencesTests.swift` | Preferences clamping/persistence, custom engine URL/key/model, History CRUD + disk reload, `existsSimilar`, search, Anki export/import round-trip with quoting, bookmarks |
| ViewModel Integration Tests | `Tests/TranslateYouTests/ViewModelIntegrationTests.swift` | TranslationViewModel end-to-end, history/favorites saving, unsupported language check, simultaneous translation + promoting result, swap with auto-detect, SettingsViewModel validation, OCRViewModel, HistoryViewModel, AppContainer |
| Batch & Backup Tests | `Tests/TranslateYouTests/BatchAndBackupTests.swift` | TextChunker, DocumentBatchTranslator, EngineHealthChecker, Backup export/restore round-trip & invalid payload rejection |
| Advanced Utilities Tests | `Tests/TranslateYouTests/AdvancedUtilitiesTests.swift` | LocalLanguageDetector scripts/ranked candidates, CustomInstanceValidator presets/loopback/LAN, TranslationCache LRU/TTL/invalidation, EngineRouter fallback & glossary, DictionaryBreakdown & PhrasebookExporter |
| XCUITest End-to-End Flows | `UITests/TranslateYouUITests/TranslateYouUITests.swift` | Type & translate with additional info, swap languages, language selector search & selection, favorite + Favorites/History screens & search, Settings engine switch + simultaneous toggle + About/Privacy Policy, TopBar About navigation |
