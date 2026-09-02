import XCTest

final class TablekeepUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testRecipeCookingAndTimerFlow() throws {
        let app = launchApp()
        let recipe = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Spinach & Pepper Frittata'")).firstMatch
        XCTAssertTrue(recipe.waitForExistence(timeout: 5))
        recipe.tap()
        let cook = app.buttons["startCookingButton"]
        XCTAssertTrue(cook.waitForExistence(timeout: 4))
        cook.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'STEP 1 OF'")).firstMatch.waitForExistence(timeout: 4))
        app.buttons.matching(NSPredicate(format: "label == 'Next'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Start timer"].waitForExistence(timeout: 3))
        app.buttons["Start timer"].tap()
        XCTAssertTrue(app.navigationBars["Start Timer"].waitForExistence(timeout: 3))
        app.buttons["Start"].tap()
        XCTAssertTrue(app.staticTexts["Step timer"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Start timer"].exists)
        XCTAssertTrue(app.staticTexts["Time’s up"].waitForExistence(timeout: 5))
        let stop = app.buttons.matching(NSPredicate(format: "label == 'Stop'")).firstMatch
        XCTAssertTrue(stop.waitForExistence(timeout: 2))
        stop.tap()
        XCTAssertTrue(app.buttons["Start timer"].waitForExistence(timeout: 2))
    }

    func testFridgeMatchingFlow() throws {
        let app = launchApp()
        let fridge = app.buttons["scanFridgeButton"]
        XCTAssertTrue(fridge.waitForExistence(timeout: 5))
        fridge.tap()
        XCTAssertTrue(app.navigationBars["Scan My Fridge"].waitForExistence(timeout: 3))
        let sample = app.buttons["sampleIngredientsButton"]
        XCTAssertTrue(sample.waitForExistence(timeout: 3))
        sample.tap()
        app.swipeUp()
        let find = app.buttons["findRecipesButton"]
        XCTAssertTrue(find.waitForExistence(timeout: 3))
        XCTAssertTrue(find.isEnabled)
        find.tap()
        XCTAssertTrue(app.navigationBars["What You Can Make"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Spinach & Pepper Frittata"].exists)
    }

    func testFiltersAndSettingsAreReachable() throws {
        let app = launchApp()
        app.buttons["Filters"].tap()
        XCTAssertTrue(app.navigationBars["Filters"].waitForExistence(timeout: 3))
        app.buttons["Done"].tap()
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.secureTextFields["OpenAI API key"].waitForExistence(timeout: 3))
    }

    func testCaptureAndManualCreationEntryPoints() throws {
        let app = launchApp()
        app.buttons["addRecipeMenu"].tap()
        XCTAssertTrue(app.buttons["Scan Recipe"].waitForExistence(timeout: 2))
        app.buttons["Scan Recipe"].tap()
        XCTAssertTrue(app.navigationBars["Scan Recipe"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Choose from Photos"].exists)
        app.buttons["Cancel"].tap()

        app.buttons["addRecipeMenu"].tap()
        app.buttons["Add Manually"].tap()
        XCTAssertTrue(app.navigationBars["Review Recipe"].waitForExistence(timeout: 3))
        let title = app.textFields["Title"]
        XCTAssertTrue(title.exists)
        title.tap()
        title.typeText(" Test")
        app.buttons["saveRecipeButton"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Untitled Recipe Test'")).firstMatch.waitForExistence(timeout: 4))
    }

    func testKosherDiscoveryIsReachable() throws {
        let app = launchApp(extraArguments: ["-ui-testing-ai-configured"])
        app.tabBars.buttons["Discover"].tap()
        XCTAssertTrue(app.navigationBars["Ask Tablekeep"].waitForExistence(timeout: 3))
        let prompt = app.descendants(matching: .any)["aiRecipeSearchPrompt"]
        XCTAssertTrue(prompt.exists)
        XCTAssertTrue(app.staticTexts["What are you in the mood for?"].exists)

        prompt.tap()
        prompt.typeText("A quick fish dinner")
        app.buttons["askAIRecipeSearchButton"].tap()

        let confirmation = app.alerts["Use OpenAI credits for this search?"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 3))
        XCTAssertTrue(confirmation.buttons["Search & Import"].exists)
        XCTAssertTrue(confirmation.buttons["Cancel"].exists)
        confirmation.buttons["Cancel"].tap()
        XCTAssertFalse(app.staticTexts["Saving complete recipes in Tablekeep"].exists)
    }

    func testRecipeCookingAssistantIsReachable() throws {
        let app = launchApp()
        let recipe = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Spinach & Pepper Frittata'")).firstMatch
        XCTAssertTrue(recipe.waitForExistence(timeout: 5))
        recipe.tap()

        let assistant = app.buttons["recipeAssistantButton"]
        XCTAssertTrue(assistant.waitForExistence(timeout: 3))
        assistant.tap()

        XCTAssertTrue(app.navigationBars["Cooking Assistant"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Ask while you cook"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["assistantQuestionField"].exists)
        XCTAssertTrue(app.buttons["gptLiveButton"].exists)
    }

    private func launchApp(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-timer-duration-override", "1"] + extraArguments
        app.launch()
        return app
    }
}
