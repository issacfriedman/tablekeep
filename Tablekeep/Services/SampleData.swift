import Foundation
import SwiftData

enum SampleData {
    @MainActor
    static func seedIfNeeded(context: ModelContext, force: Bool = false) {
        let descriptor = FetchDescriptor<RecipeRecord>()
        let count = (try? context.fetchCount(descriptor)) ?? 0
        guard force || count == 0 else { return }
        if force, let records = try? context.fetch(descriptor) { records.forEach(context.delete) }
        recipes.forEach { context.insert(RecipeRecord(payload: $0)) }
        context.insert(RecipeCollection(name: "Family favorites"))
        try? context.save()
    }

    static let recipes: [RecipePayload] = [
        RecipePayload(title: "Grandma’s Apple Pie", summary: "A handwritten family classic with a flaky crust.", source: "Grandma Rose",
                      originalServings: 8, course: .dessert, prepMinutes: 30, activeMinutes: 30, cookMinutes: 45, totalMinutes: 75,
                      ingredients: [
                        ingredient(6, "cups", "sliced apples"), ingredient(0.75, "cup", "sugar"), ingredient(0.25, "cup", "brown sugar"),
                        ingredient(2, "tbsp", "flour"), ingredient(1, "tsp", "cinnamon"), ingredient(0.25, "tsp", "nutmeg", confidence: 0.62),
                        ingredient(1, "tbsp", "lemon juice"), ingredient(2, "", "pie crusts")
                      ], steps: [
                        step("Heat the oven to 425°F. Fit one crust into a pie dish."),
                        step("Toss the apples with the sugars, flour, cinnamon, nutmeg, and lemon juice."),
                        step("Fill the crust, cover with the second crust, and cut vents."),
                        step("Bake for 15 minutes.", seconds: 900), step("Reduce to 350°F and bake until golden, 40–50 minutes.", seconds: 2700)
                      ], notes: "The original card says to let it cool before slicing.", tags: ["Family", "Baking"], allergens: ["Gluten"], dietaryAttributes: ["Vegetarian"], containsDairy: false, containsMeat: false,
                      nutrition: NutritionEstimate(calories: 380, totalFat: 16, saturatedFat: 6, carbohydrates: 58, fiber: 4, sugars: 31, protein: 4, sodium: 310, confidence: 0.68, ingredientInterpretations: ["Two standard 9-inch pie crusts", "Medium apples"]), originalRecognizedText: "Apple Pie\n6 cups sliced apples…", inferredFields: ["Nutrition", "Dessert"], omittedFields: []),
        RecipePayload(title: "Lemon Chicken", summary: "Bright skillet chicken for busy evenings.", source: "Weeknight notebook", originalServings: 4,
                      course: .main, prepMinutes: 10, activeMinutes: 15, cookMinutes: 25, totalMinutes: 35,
                      ingredients: [ingredient(4, "", "chicken breasts"), ingredient(1, "", "lemon"), ingredient(2, "tbsp", "olive oil"), ingredient(2, "cloves", "garlic"), ingredient(nil, "", "salt"), ingredient(nil, "", "black pepper")],
                      steps: [step("Season the chicken with salt and pepper."), step("Brown chicken in olive oil for 6 minutes per side.", seconds: 360), step("Add garlic and lemon juice; simmer for 8 minutes.", seconds: 480)], tags: ["Weeknight", "High-protein"], allergens: [], dietaryAttributes: ["Gluten-free", "Dairy-free"], meatTypes: ["Chicken"], containsDairy: false, containsMeat: true,
                      substitutions: [IngredientSubstitution(ingredientName: "chicken breasts", replacement: "boneless chicken thighs", ratio: "1:1 by weight", bestFor: "A juicier skillet version", changes: "Richer flavor and a slightly longer cook time", kosherImpact: "Keeps the dish meat; use certified kosher poultry.", allergenWarning: "No common allergen change.", confidence: 0.94)]),
        RecipePayload(title: "Spinach & Pepper Frittata", summary: "A fast breakfast built from fridge staples.", source: "Tablekeep sample", originalServings: 4,
                      course: .breakfast, prepMinutes: 10, activeMinutes: 15, cookMinutes: 15, totalMinutes: 25,
                      ingredients: [ingredient(7, "", "eggs"), ingredient(2, "cups", "spinach"), ingredient(1, "", "bell pepper"), ingredient(0.5, "cup", "cheddar cheese"), ingredient(1, "tbsp", "olive oil"), ingredient(nil, "", "salt")],
                      steps: [step("Whisk the eggs with salt."), step("Sauté pepper and spinach for 5 minutes.", seconds: 300), step("Add eggs and cheese; cook until set, about 12 minutes.", seconds: 720)], tags: ["Quick"], allergens: ["Eggs", "Dairy"], dietaryAttributes: ["Vegetarian", "Gluten-free"], containsDairy: true, containsMeat: false),
        RecipePayload(title: "Creamy Vegetable Soup", summary: "A flexible soup for leftover vegetables.", source: "Kitchen binder", originalServings: 6,
                      course: .soup, prepMinutes: 20, activeMinutes: 20, cookMinutes: 35, totalMinutes: 55,
                      ingredients: [ingredient(3, "", "carrots"), ingredient(2, "", "potatoes"), ingredient(1, "", "onion"), ingredient(4, "cups", "vegetable stock"), ingredient(1, "cup", "cream"), ingredient(1, "tbsp", "butter"), ingredient(nil, "", "salt")],
                      steps: [step("Chop the vegetables."), step("Cook onion in butter for 5 minutes.", seconds: 300), step("Add vegetables and stock; simmer for 25 minutes.", seconds: 1500), step("Blend partly and stir in cream.")], tags: ["Comfort food"], allergens: ["Dairy"], dietaryAttributes: ["Vegetarian"], containsDairy: true, containsMeat: false)
    ]

    private static func ingredient(_ quantity: Double?, _ unit: String, _ name: String, confidence: Double = 1) -> RecipeIngredient {
        RecipeIngredient(name: name, canonicalName: IngredientMatcher.canonical(name), originalText: [quantity.map(KitchenQuantityFormatter.friendly), unit, name].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " "), quantity: quantity, unit: unit, confidence: confidence, isConfirmed: confidence >= 0.75, origin: confidence < 0.75 ? .inferred : .user)
    }

    private static func step(_ text: String, seconds: Int? = nil) -> RecipeStep {
        RecipeStep(text: text, durationSeconds: seconds, origin: .user)
    }
}
