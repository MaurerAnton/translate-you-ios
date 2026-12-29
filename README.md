# Translate You for iOS

<!-- SPDX-License-Identifier: GPL-3.0-only -->

A native Swift + SwiftUI iOS port of **Translate You** (`you-apps/TranslateYou`, upstream commit `5edfcf2`), a privacy-focused translator supporting 19 open-source and proprietary translation engines, simultaneous multi-engine translation, dictionary definitions, text-to-speech, on-device Apple Vision OCR image translation, translation history, favorites, and full customization.

## Highlights

- **19 Translation Engines** behind a unified `TranslationEngine` protocol:
  - Open Source / Self-hostable: Mozhi, LibreTranslate, Lingva, SimplyTranslate, MinT (Wikimedia), Apertium, OneRing
  - Proprietary / Web: DeepL (Authenticated Free API, Authenticated Paid API, Browser), Kagi Translate, MyMemory, Yandex, Glosbe, PONS, LaraTranslate, Iciba, Bing, Papago
- **Simultaneous Translation**: fetch and compare results across multiple engines concurrently and promote any engine result to primary with one tap.
- **Rich Dictionary & Additional Info**: detected language, transliterations, definitions (type, definition, example, synonym), similar words, examples, alternative translations, and Markdown flashcard export.
- **Text-to-Speech**: native `AVSpeechSynthesizer` plus remote engine audio playback (`AVAudioPlayer`) with a 10-entry LRU audio cache.
- **Image / Photo OCR Translation**: native Apple `Vision` (`VNRecognizeTextRequest`) + `PhotosPicker` with image crop, annotated component translation preview, and on-device OCR language preferences.
- **Voice Input**: native Apple Speech framework (`SFSpeechRecognizer`) voice-to-text translation input.
- **History & Favorites**: persistent JSON store with search, compact-mode toggle, skip-similar entries, delete swipe, clear all, and Anki-compatible semicolon/tab text export and import.
- **Full Settings & Themes**: engine switcher with per-engine instance URLs (plus presets), API keys, model selectors, custom instance validation, simultaneous engine toggles, translation delay slider, character warning limit, System/Light/Dark/Black (AMOLED) themes, accent color presets, and About/GPLv3/Privacy Policy screens.

## Requirements

- iOS 16.0+
- Xcode 16.0+ / Swift 5.10
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) for project generation

## Building & Testing

```bash
xcodegen generate
xcodebuild test \
  -project TranslateYou.xcodeproj \
  -scheme TranslateYou \
  -destination "platform=iOS Simulator,name=iPhone 16"
```

## Architecture

- `Sources/TranslateYouCore`: Reusable static library (`TranslateYouCore`) containing all 19 translation engines, request transport (`EngineTransport`/`EngineHTTPClient`), models, `PreferencesStore`, `HistoryStore`, `SpeechService`, `VisionOCRService`, `SpeechRecognizerService`, `LocalLanguageDetector`, `EngineRouter`, `TranslationCache`, `TranslationBackupService`, and ViewModels (`TranslationViewModel`, `HistoryViewModel`, `SettingsViewModel`, `OCRViewModel`, `AppContainer`).
- `Sources/TranslateYouApp`: SwiftUI application shell (`TranslateYou`), Material You-inspired theming, Translation screen, Language Selector, History/Favorites screens, Settings screen, OCR & Crop views, Voice Input, Dictionary Breakdown, Engine Capabilities, and About/Privacy Policy views.
- `Tests/TranslateYouTests`: XCTest unit & integration suite linking only `TranslateYouCore` and exercising all 19 engines via mock `URLProtocol`, storage/preferences round-trips, backup export/restore, batch chunker, routing/cache, and ViewModels.
- `UITests/TranslateYouUITests`: Real XCUITest end-to-end user journeys running deterministically with `--uitesting-mock-engines`.

## Credits & License

Licensed under **GPL-3.0-only**. Based on upstream [you-apps/TranslateYou](https://github.com/you-apps/TranslateYou) (commit `5edfcf2`). See `NOTICE` and `PARITY.md` for full attribution and upstream parity mapping.
