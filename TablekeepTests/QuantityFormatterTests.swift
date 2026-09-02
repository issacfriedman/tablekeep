import XCTest
@testable import Tablekeep

final class QuantityFormatterTests: XCTestCase {
    func testParsesMixedAndUnicodeFractions() {
        XCTAssertEqual(QuantityParser.parse("1 1/2")!, 1.5, accuracy: 0.001)
        XCTAssertEqual(QuantityParser.parse("2¾")!, 2.75, accuracy: 0.001)
        XCTAssertEqual(QuantityParser.parse("⅓")!, 1.0 / 3.0, accuracy: 0.001)
    }

    func testScalingRangePreservesRange() {
        let ingredient = RecipeIngredient(name: "apples", quantity: 2, upperQuantity: 3, unit: "cups")
        XCTAssertEqual(KitchenQuantityFormatter.display(ingredient, multiplier: 2, preference: .original), "4–6 cups apples")
    }

    func testAwkwardTablespoonBecomesTeaspoons() {
        let ingredient = RecipeIngredient(name: "vanilla", quantity: 2.0 / 3.0, unit: "tbsp")
        XCTAssertEqual(KitchenQuantityFormatter.display(ingredient, multiplier: 1, preference: .us), "2 tsp vanilla")
    }

    func testNonScalablePhraseIsUnchanged() {
        let ingredient = RecipeIngredient(name: "salt", originalText: "salt to taste")
        XCTAssertEqual(KitchenQuantityFormatter.display(ingredient, multiplier: 4, preference: .metric), "salt to taste")
    }
}

