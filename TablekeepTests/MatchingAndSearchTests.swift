import XCTest
@testable import Tablekeep

@MainActor
final class MatchingAndSearchTests: XCTestCase {
    func testAliasesProduceExactIngredientMatch() {
        let payload = RecipePayload(title: "Soup", ingredients: [RecipeIngredient(name: "scallions", canonicalName: "scallions")])
        let recipe = RecipeRecord(payload: payload)
        let result = IngredientMatcher.rank(recipes: [recipe], available: [DetectedIngredient(name: "green onions")], householdStaples: [])
        XCTAssertEqual(result.first?.percentage, 100)
        XCTAssertTrue(result.first?.isReady == true)
    }

    func testMilkDoesNotMatchCoconutMilk() {
        let payload = RecipePayload(title: "Custard", ingredients: [RecipeIngredient(name: "milk", canonicalName: "milk")])
        let recipe = RecipeRecord(payload: payload)
        let result = IngredientMatcher.rank(recipes: [recipe], available: [DetectedIngredient(name: "coconut milk")], householdStaples: [])
        XCTAssertEqual(result.first?.available.count, 0)
        XCTAssertEqual(result.first?.missingRequired, ["milk"])
    }

    func testSearchCombinesQueryAndFilters() {
        let payload = RecipePayload(title: "Lemon Chicken", source: "Family", course: .main, activeMinutes: 20,
                                    ingredients: [RecipeIngredient(name: "lemon")], dietaryAttributes: ["Gluten-free"],
                                    containsDairy: false, containsMeat: true)
        let recipe = RecipeRecord(payload: payload)
        var filters = SearchFilters()
        filters.maxActiveMinutes = 30
        filters.course = .main
        filters.dairy = .excludes
        XCTAssertTrue(RecipeSearchEngine.matches(recipe, query: "lemon", filters: filters))
        filters.meat = .excludes
        XCTAssertFalse(RecipeSearchEngine.matches(recipe, query: "lemon", filters: filters))
    }

    func testMissingTimeMetadataIsNotSilentlyExcluded() {
        let recipe = RecipeRecord(payload: RecipePayload(title: "Old Card"))
        var filters = SearchFilters()
        filters.maxTotalMinutes = 30
        XCTAssertTrue(RecipeSearchEngine.matches(recipe, query: "", filters: filters))
    }
}

