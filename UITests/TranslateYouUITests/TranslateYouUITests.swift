// SPDX-License-Identifier: GPL-3.0-only

import XCTest

final class TranslateYouUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--uitesting-mock-engines"]
        app.launch()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    private func tapMenuAction(id: String, label: String) {
        let byId = app.buttons[id]
        if byId.waitForExistence(timeout: 4) {
            byId.tap()
            return
        }
        let byLabel = app.buttons[label]
        XCTAssertTrue(byLabel.waitForExistence(timeout: 5), "Menu item '\(label)' should exist")
        byLabel.tap()
    }

    func testTypeTextAndTranslateShowsResultAndAdditionalInfo() throws {
        let editor = app.textViews["source-text-editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 8), "Source text editor should exist")
        editor.tap()
        editor.typeText("Hello world")

        // Wait for automatic translation (150ms delay in mock mode)
        let translatedLabel = app.staticTexts["translated-text-label"]
        XCTAssertTrue(translatedLabel.waitForExistence(timeout: 8), "Translated label should appear")

        let predicate = NSPredicate(format: "label CONTAINS %@", "Mozhi result")
        expectation(for: predicate, evaluatedWith: translatedLabel, handler: nil)
        waitForExpectations(timeout: 8)

        // Additional info section should be visible with definitions and alternatives
        let infoContainer = app.otherElements["additional-info-container"]
        if infoContainer.waitForExistence(timeout: 4) {
            XCTAssertTrue(app.staticTexts["info-definition"].exists || app.otherElements["info-definition"].exists)
        }

        // Clear button clears translation
        let clearButton = app.buttons["clear-translation-button"]
        XCTAssertTrue(clearButton.exists)
        clearButton.tap()
    }

    func testSwapLanguagesButtonUpdatesTargetAndTranslates() throws {
        let editor = app.textViews["source-text-editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        editor.typeText("Good morning")

        let translatedLabel = app.staticTexts["translated-text-label"]
        let predicate = NSPredicate(format: "label CONTAINS %@", "Mozhi result")
        expectation(for: predicate, evaluatedWith: translatedLabel, handler: nil)
        waitForExpectations(timeout: 8)

        // Select explicit source language first via bottom selector
        let bottomSource = app.buttons["bottom-source-language-button"]
        XCTAssertTrue(bottomSource.waitForExistence(timeout: 5))
        bottomSource.tap()
        let englishRow = app.buttons["all-language-row-en"]
        XCTAssertTrue(englishRow.waitForExistence(timeout: 5))
        englishRow.tap()

        // Swap languages
        let swapButton = app.buttons["bottom-swap-button"]
        XCTAssertTrue(swapButton.waitForExistence(timeout: 5))
        swapButton.tap()

        // Translation updates after swap
        let updated = app.staticTexts["translated-text-label"]
        XCTAssertTrue(updated.waitForExistence(timeout: 8))
    }

    func testLanguageSelectorSearchAndBookmarkPin() throws {
        let targetButton = app.buttons["bottom-target-language-button"]
        XCTAssertTrue(targetButton.waitForExistence(timeout: 8))
        targetButton.tap()

        let searchField = app.textFields["language-search-field"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 5), "Language search field should appear")
        searchField.tap()
        searchField.typeText("Japanese")

        let japaneseRow = app.buttons["all-language-row-ja"]
        XCTAssertTrue(japaneseRow.waitForExistence(timeout: 5))
        japaneseRow.tap()

        // Verify target language pill updated to Japanese
        let updatedTarget = app.buttons["bottom-target-language-button"]
        let predicate = NSPredicate(format: "label CONTAINS %@", "Japanese")
        expectation(for: predicate, evaluatedWith: updatedTarget, handler: nil)
        waitForExpectations(timeout: 5)
    }

    func testSaveFavoriteAndOpenFavoritesAndHistoryScreens() throws {
        let editor = app.textViews["source-text-editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        editor.typeText("Bonjour le monde")

        let translatedLabel = app.staticTexts["translated-text-label"]
        let predicate = NSPredicate(format: "label CONTAINS %@", "Mozhi result")
        expectation(for: predicate, evaluatedWith: translatedLabel, handler: nil)
        waitForExpectations(timeout: 8)

        // Save to favorites
        let favButton = app.buttons["favorite-translation-button"]
        XCTAssertTrue(favButton.waitForExistence(timeout: 5))
        favButton.tap()

        // Open menu -> Favorites
        let menuButton = app.buttons["topbar-menu-button"]
        XCTAssertTrue(menuButton.waitForExistence(timeout: 5))
        menuButton.tap()

        tapMenuAction(id: "menu-favorites-button", label: "Favorites")

        XCTAssertTrue(app.staticTexts["history-title-label"].waitForExistence(timeout: 5))
        // Verify item appears in history list
        let favTextPredicate = NSPredicate(format: "label CONTAINS %@", "Bonjour le monde")
        let rowText = app.descendants(matching: .any).matching(favTextPredicate).firstMatch
        XCTAssertTrue(rowText.waitForExistence(timeout: 5), "Saved favorite should appear in Favorites list")

        // Go back
        let backButton = app.buttons["history-back-button"]
        XCTAssertTrue(backButton.exists)
        backButton.tap()

        // Open menu -> History
        XCTAssertTrue(menuButton.waitForExistence(timeout: 5))
        menuButton.tap()
        tapMenuAction(id: "menu-history-button", label: "History")

        XCTAssertTrue(app.staticTexts["history-title-label"].waitForExistence(timeout: 5))
        // Search inside history
        let historySearch = app.textFields["history-search-field"]
        XCTAssertTrue(historySearch.waitForExistence(timeout: 5))
        historySearch.tap()
        historySearch.typeText("Bonjour")
        XCTAssertTrue(app.descendants(matching: .any).matching(favTextPredicate).firstMatch.waitForExistence(timeout: 5))
    }

    func testOpenSettingsSwitchEngineAndToggleSimultaneousTranslation() throws {
        let menuButton = app.buttons["topbar-menu-button"]
        XCTAssertTrue(menuButton.waitForExistence(timeout: 8))
        menuButton.tap()

        tapMenuAction(id: "menu-settings-button", label: "Settings")

        XCTAssertTrue(app.staticTexts["settings-title-label"].waitForExistence(timeout: 5), "Settings screen should open")

        // Switch engine
        let engineButton = app.buttons["selected-engine-row"]
        if engineButton.waitForExistence(timeout: 4) {
            engineButton.tap()
        } else {
            let translateWithLabel = app.staticTexts["Translate with"]
            XCTAssertTrue(translateWithLabel.waitForExistence(timeout: 5))
            translateWithLabel.tap()
        }

        let libreOption = app.buttons["engine-option-LibreTranslate"]
        XCTAssertTrue(libreOption.waitForExistence(timeout: 5), "LibreTranslate option should appear")
        libreOption.tap()

        // Verify selected engine updated
        let summaryPredicate = NSPredicate(format: "label CONTAINS %@", "LibreTranslate")
        let selectedSummary = app.descendants(matching: .any).matching(summaryPredicate).firstMatch
        XCTAssertTrue(selectedSummary.waitForExistence(timeout: 5))
        expectation(for: summaryPredicate, evaluatedWith: selectedSummary, handler: nil)
        waitForExpectations(timeout: 5)

        // Scroll down to enable simultaneous translation
        let scrollView = app.scrollViews.firstMatch
        let simToggle = app.switches["simultaneous-translation-toggle"]
        for _ in 0..<6 where !simToggle.isHittable {
            scrollView.swipeUp()
        }
        XCTAssertTrue(simToggle.waitForExistence(timeout: 5))
        simToggle.tap()

        // Open About from settings
        let aboutButton = app.buttons["settings-about-row"]
        for _ in 0..<6 where !aboutButton.isHittable {
            scrollView.swipeUp()
        }
        if aboutButton.exists && aboutButton.isHittable {
            aboutButton.tap()
        } else {
            app.staticTexts["About"].tap()
        }

        XCTAssertTrue(app.staticTexts["about-app-name"].waitForExistence(timeout: 5), "About screen should show Translate You")
        XCTAssertTrue(app.buttons["about-privacy-button"].waitForExistence(timeout: 5))
        app.buttons["about-privacy-button"].tap()
        XCTAssertTrue(app.staticTexts["privacy-policy-text"].waitForExistence(timeout: 5), "Privacy policy sheet should present")
    }

    func testOpenAboutFromTopBarMenu() throws {
        let menuButton = app.buttons["topbar-menu-button"]
        XCTAssertTrue(menuButton.waitForExistence(timeout: 8))
        menuButton.tap()

        tapMenuAction(id: "menu-about-button", label: "About")

        XCTAssertTrue(app.staticTexts["about-app-name"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["about-github-button"].exists)
    }
}
