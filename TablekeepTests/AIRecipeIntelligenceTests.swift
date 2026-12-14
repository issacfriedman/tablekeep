import XCTest
import SwiftData
@testable import Tablekeep

final class AIRecipeIntelligenceTests: XCTestCase {
    func testOlderRecipePayloadDecodesWithoutAIInsights() throws {
        let encoded = try JSONEncoder().encode(RecipePayload(title: "Legacy Kugel"))
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "interpretations")
        object.removeValue(forKey: "substitutions")

        let legacyData = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(RecipePayload.self, from: legacyData)

        XCTAssertEqual(decoded.title, "Legacy Kugel")
        XCTAssertNil(decoded.interpretations)
        XCTAssertNil(decoded.substitutions)
    }

    func testKosherRecipeImportAcceptsOnlyCompleteTrustedRecipePages() {
        let trusted = kosherImport(sourceURL: "https://www.kosher.com/recipe/friday-night-chicken-5567")
        let wrongDomain = kosherImport(sourceURL: "https://example.com/recipe/friday-night-chicken")
        let nonRecipePage = kosherImport(sourceURL: "https://www.kosher.com/article/chicken-ideas")
        let incomplete = KosherRecipeImport(
            sourceURL: "https://www.kosher.com/recipe/empty",
            imageURL: "",
            author: "",
            recipe: RecipePayload(title: "Empty")
        )

        XCTAssertNotNil(trusted.trustedSourceURL)
        XCTAssertTrue(trusted.isImportable)
        XCTAssertNil(wrongDomain.trustedSourceURL)
        XCTAssertNil(nonRecipePage.trustedSourceURL)
        XCTAssertFalse(incomplete.isImportable)
    }

    func testKosherRecipeImportPreparesLocalRecipeAndValidatesImageHost() {
        let imported = kosherImport(
            sourceURL: "https://www.kosher.com/recipe/friday-night-chicken-5567/",
            imageURL: "https://images.kosher.com/uploads/chicken.jpg"
        )

        XCTAssertNotNil(imported.trustedImageURL)
        XCTAssertEqual(imported.preparedPayload.source, imported.sourceURL)
        XCTAssertTrue(imported.preparedPayload.tags.contains("Kosher.com"))
        XCTAssertTrue(imported.preparedPayload.notes.contains("Recipe by Author on Kosher.com"))

        var maliciousImage = imported
        maliciousImage.imageURL = "https://kosher.com.example.com/chicken.jpg"
        XCTAssertNil(maliciousImage.trustedImageURL)
    }

    @MainActor
    func testGeneratedCoverDoesNotReplaceOriginalCardImages() {
        let original = Data("original-card".utf8)
        let generated = Data("generated-cover".utf8)
        let recipe = RecipeRecord(payload: RecipePayload(title: "Challah"), images: [original])

        recipe.generatedCoverImageData = generated

        XCTAssertEqual(recipe.displayCoverImageData, generated)
        XCTAssertEqual(recipe.images, [original])
    }

    @MainActor
    func testGeneratedStepImagesStayAttachedToTheirSteps() {
        let first = RecipeStep(text: "Chop the onions.")
        let second = RecipeStep(text: "Simmer until tender.")
        let recipe = RecipeRecord(payload: RecipePayload(title: "Soup", steps: [first, second]))
        let firstImage = Data("first-step".utf8)
        let secondImage = Data("second-step".utf8)

        recipe.setGeneratedImage(firstImage, for: first.id)
        recipe.setGeneratedImage(secondImage, for: second.id)

        XCTAssertEqual(recipe.generatedImage(for: first.id), firstImage)
        XCTAssertEqual(recipe.generatedImage(for: second.id), secondImage)
        recipe.setGeneratedImage(nil, for: first.id)
        XCTAssertNil(recipe.generatedImage(for: first.id))
        XCTAssertEqual(recipe.generatedImage(for: second.id), secondImage)
    }

    @MainActor
    func testEditingAStepInvalidatesOnlyItsGeneratedBackground() {
        let first = RecipeStep(text: "Chop the onions.")
        let second = RecipeStep(text: "Simmer until tender.")
        let recipe = RecipeRecord(payload: RecipePayload(title: "Soup", steps: [first, second]))
        recipe.setGeneratedImage(Data("first".utf8), for: first.id)
        recipe.setGeneratedImage(Data("second".utf8), for: second.id)

        var editedFirst = first
        editedFirst.text = "Finely chop the onions."
        recipe.payload = RecipePayload(title: "Soup", steps: [editedFirst, second])

        XCTAssertNil(recipe.generatedImage(for: first.id))
        XCTAssertNotNil(recipe.generatedImage(for: second.id))
    }

    func testAIInsightsRoundTripThroughRecipePayload() throws {
        let interpretation = AIInterpretation(field: "ingredients[0].quantity", sourceText: "I c.", interpretedAs: "1 cup", alternatives: ["1/2 cup"], explanation: "The image and yield support one cup.", confidence: 0.72)
        let substitution = IngredientSubstitution(ingredientName: "butter", replacement: "pareve margarine", ratio: "1:1", bestFor: "Baking", changes: "Slightly different flavor", kosherImpact: "Can keep a dairy-free recipe pareve when the product is certified pareve.", allergenWarning: "Check soy ingredients.", confidence: 0.86)
        let payload = RecipePayload(title: "Cake", interpretations: [interpretation], substitutions: [substitution])

        let decoded = try JSONDecoder().decode(RecipePayload.self, from: JSONEncoder().encode(payload))

        XCTAssertEqual(decoded.interpretations?.first?.interpretedAs, "1 cup")
        XCTAssertEqual(decoded.substitutions?.first?.replacement, "pareve margarine")
    }

    @MainActor
    func testAssistantConversationIsSavedWithoutChangingRecipe() {
        let recipe = RecipeRecord(payload: RecipePayload(title: "Family Challah"))
        let originalPayload = recipe.payload
        let conversation = [
            RecipeAssistantMessage(role: .user, text: "What does half a cup mean?"),
            RecipeAssistantMessage(role: .assistant, text: "Half a US cup is 8 tablespoons.")
        ]

        recipe.assistantMessages = conversation

        XCTAssertEqual(recipe.assistantMessages, conversation)
        XCTAssertEqual(recipe.payload, originalPayload)
    }

    func testRealtimeURLUsesRealtimeWebSocketAndSelectedModel() throws {
        let url = try XCTUnwrap(GPTLiveCookingSession.realtimeURL(
            from: "https://api.openai.com/v1/responses",
            model: "gpt-realtime-2.1"
        ))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))

        XCTAssertEqual(components.scheme, "wss")
        XCTAssertEqual(components.host, "api.openai.com")
        XCTAssertEqual(components.path, "/v1/realtime")
        XCTAssertEqual(components.queryItems, [URLQueryItem(name: "model", value: "gpt-realtime-2.1")])
    }

    func testRealtimeURLRejectsNonSecureEndpoints() {
        XCTAssertNil(GPTLiveCookingSession.realtimeURL(
            from: "http://api.openai.com/v1/responses",
            model: "gpt-realtime-2.1"
        ))
        XCTAssertNil(GPTLiveCookingSession.realtimeURL(from: "not a URL", model: "gpt-realtime-2.1"))
    }

    func testRealtimeConversationContextRestoresRecentRecipeHistory() {
        var messages = (1...21).map {
            RecipeAssistantMessage(role: .user, text: "Question \($0)")
        }
        messages.append(RecipeAssistantMessage(role: .assistant, text: "Use the smaller pan.\nThen reduce the baking time."))

        let context = GPTLiveCookingSession.conversationContext(messages)

        XCTAssertFalse(context.contains("Question 1\n"))
        XCTAssertTrue(context.contains("Cook: Question 3"))
        XCTAssertTrue(context.contains("Assistant: Use the smaller pan.\nThen reduce the baking time."))
        XCTAssertLessThanOrEqual(context.components(separatedBy: "\n\n").count, 20)
    }

    func testAssistantParsesResponsesAndRealtimeToolCalls() throws {
        let arguments = #"{"step_number":2,"completed":true}"#
        let response: [String: Any] = [
            "output": [[
                "type": "function_call",
                "call_id": "call_123",
                "name": "set_step_completed",
                "arguments": arguments
            ]]
        ]
        let call = try XCTUnwrap(CookingAssistantTools.calls(from: response).first)
        XCTAssertEqual(call.name, "set_step_completed")
        XCTAssertEqual(call.arguments, arguments)

        let event: [String: Any] = [
            "type": "response.function_call_arguments.done",
            "call_id": "call_live",
            "name": "set_servings",
            "arguments": #"{"servings":6}"#
        ]
        XCTAssertEqual(CookingAssistantTools.call(fromRealtimeEvent: event)?.callID, "call_live")
        XCTAssertTrue(CookingAssistantTools.definitions.allSatisfy { $0["strict"] as? Bool == true })
        XCTAssertTrue(CookingAssistantTools.realtimeDefinitions.allSatisfy { $0["strict"] == nil })
        XCTAssertTrue(JSONSerialization.isValidJSONObject(CookingAssistantTools.definitions))
    }

    @MainActor
    func testAssistantToolsPersistServingsAndCompletedSteps() async throws {
        let container = try ModelContainer(
            for: RecipeRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let first = RecipeStep(text: "Mix ingredients")
        let second = RecipeStep(text: "Bake")
        let recipe = RecipeRecord(payload: RecipePayload(title: "Cake", originalServings: 4, steps: [first, second]))
        container.mainContext.insert(recipe)
        let executor = CookingAssistantToolExecutor(
            recipe: recipe,
            timerManager: .shared,
            modelContext: container.mainContext
        )

        let servingsResult = await executor.execute(CookingAssistantToolCall(
            callID: "servings",
            name: "set_servings",
            arguments: #"{"servings":8}"#
        ))
        let stepResult = await executor.execute(CookingAssistantToolCall(
            callID: "step",
            name: "set_step_completed",
            arguments: #"{"step_number":2,"completed":true}"#
        ))

        XCTAssertTrue(servingsResult.contains(#""success":true"#))
        XCTAssertTrue(stepResult.contains(#""success":true"#))
        XCTAssertEqual(recipe.activeServingCount, 8)
        XCTAssertTrue(recipe.isStepCompleted(second.id))
        XCTAssertFalse(recipe.isStepCompleted(first.id))
    }

    @MainActor
    func testAssistantToolsEditIngredientsStepsAndRecipeDetails() async throws {
        let container = try ModelContainer(
            for: RecipeRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let ingredient = RecipeIngredient(
            name: "butter",
            canonicalName: "butter",
            originalText: "1 cup butter",
            quantity: 1,
            unit: "cup"
        )
        let step = RecipeStep(text: "Melt the butter.", linkedIngredientNames: ["butter"])
        let nutrition = NutritionEstimate(calories: 100, confidence: 0.8)
        let recipe = RecipeRecord(payload: RecipePayload(
            title: "Cake",
            originalServings: 4,
            ingredients: [ingredient],
            steps: [step],
            allergens: ["milk"],
            dietaryAttributes: ["dairy"],
            containsDairy: true,
            nutrition: nutrition
        ))
        container.mainContext.insert(recipe)
        let executor = CookingAssistantToolExecutor(recipe: recipe, timerManager: .shared, modelContext: container.mainContext)

        let substitution = await executor.execute(CookingAssistantToolCall(
            callID: "substitute",
            name: "substitute_ingredient",
            arguments: #"{"ingredient_number":1,"replacement_name":"olive oil","replacement_quantity":0.75,"replacement_upper_quantity":null,"replacement_unit":"cup","preparation":"","reason":"Use three quarters as much."}"#
        ))
        XCTAssertTrue(substitution.contains(#""success":true"#))
        XCTAssertEqual(recipe.payload.ingredients[0].name, "olive oil")
        XCTAssertEqual(recipe.payload.steps[0].linkedIngredientNames, ["olive oil"])
        XCTAssertNil(recipe.payload.nutrition)
        XCTAssertNil(recipe.payload.containsDairy)
        XCTAssertTrue(recipe.payload.allergens.isEmpty)

        _ = await executor.execute(CookingAssistantToolCall(
            callID: "ingredient",
            name: "update_ingredient",
            arguments: #"{"ingredient_number":1,"name":"extra virgin olive oil","quantity":0.5,"upper_quantity":null,"unit":"cup","preparation":"divided","is_optional":false,"section":"Ingredients"}"#
        ))
        XCTAssertEqual(recipe.payload.ingredients[0].quantity, 0.5)
        XCTAssertEqual(recipe.payload.ingredients[0].preparation, "divided")

        _ = await executor.execute(CookingAssistantToolCall(
            callID: "add-ingredient",
            name: "add_ingredient",
            arguments: #"{"name":"lemon zest","quantity":1,"upper_quantity":null,"unit":"teaspoon","preparation":"finely grated","is_optional":false,"section":"Ingredients"}"#
        ))
        XCTAssertEqual(recipe.payload.ingredients.count, 2)

        _ = await executor.execute(CookingAssistantToolCall(
            callID: "step",
            name: "update_step",
            arguments: #"{"step_number":1,"text":"Whisk in the oil.","duration_seconds":60,"temperature":null,"section":"Method","linked_ingredient_numbers":[1]}"#
        ))
        XCTAssertEqual(recipe.payload.steps[0].text, "Whisk in the oil.")
        XCTAssertEqual(recipe.payload.steps[0].durationSeconds, 60)

        _ = await executor.execute(CookingAssistantToolCall(
            callID: "add-step",
            name: "add_step",
            arguments: #"{"position":2,"text":"Fold in the zest.","duration_seconds":null,"temperature":null,"section":"Method","linked_ingredient_numbers":[2]}"#
        ))
        XCTAssertEqual(recipe.payload.steps.count, 2)
        XCTAssertEqual(recipe.payload.steps[1].linkedIngredientNames, ["lemon zest"])

        _ = await executor.execute(CookingAssistantToolCall(
            callID: "title",
            name: "update_recipe_field",
            arguments: #"{"field":"title","string_value":"Lemon Cake","number_value":null,"clear_value":false}"#
        ))
        XCTAssertEqual(recipe.title, "Lemon Cake")

        _ = await executor.execute(CookingAssistantToolCall(
            callID: "remove-step",
            name: "remove_step",
            arguments: #"{"step_number":2}"#
        ))
        _ = await executor.execute(CookingAssistantToolCall(
            callID: "remove-ingredient",
            name: "remove_ingredient",
            arguments: #"{"ingredient_number":2}"#
        ))
        XCTAssertEqual(recipe.payload.steps.count, 1)
        XCTAssertEqual(recipe.payload.ingredients.count, 1)
    }

    @MainActor
    func testEditingRecipePrunesRemovedCompletedSteps() {
        let first = RecipeStep(text: "Mix ingredients")
        let removed = RecipeStep(text: "Rest")
        let recipe = RecipeRecord(payload: RecipePayload(title: "Bread", steps: [first, removed]))
        recipe.setStep(removed.id, completed: true)

        recipe.payload = RecipePayload(title: "Bread", steps: [first])

        XCTAssertFalse(recipe.isStepCompleted(removed.id))
    }

    func testAssistantMarkdownPreservesWhitespaceAndHidesBlockSyntax() {
        let source = "## Steps\n\n- Mix  **very**  gently\n\tKeep this indented"
        let rendered = AssistantMarkdownRenderer.render(source)

        XCTAssertEqual(
            String(rendered.characters),
            "Steps\n\n• Mix  very  gently\n    Keep this indented"
        )
        XCTAssertFalse(String(rendered.characters).contains("**"))
        XCTAssertFalse(String(rendered.characters).contains("##"))
    }

    func testEmbeddingEndpointUsesConfiguredAPIRoot() throws {
        let url = try XCTUnwrap(AIService.siblingEndpoint(
            from: "https://api.openai.com/v1/responses",
            resource: "embeddings"
        ))
        XCTAssertEqual(url.absoluteString, "https://api.openai.com/v1/embeddings")
        XCTAssertNil(AIService.siblingEndpoint(from: "http://api.openai.com/v1/responses", resource: "embeddings"))
    }

    func testBackgroundRequestFingerprintIsStableForEquivalentJSON() throws {
        let endpoint = try XCTUnwrap(URL(string: "https://api.openai.com/v1/responses"))
        let first: [String: Any] = [
            "model": "gpt-5.6",
            "input": ["prompt": "Read this recipe", "pages": [1, 2]],
            "background": true
        ]
        let reordered: [String: Any] = [
            "background": true,
            "input": ["pages": [1, 2], "prompt": "Read this recipe"],
            "model": "gpt-5.6"
        ]

        XCTAssertEqual(
            try AIService.requestFingerprint(body: first, endpoint: endpoint),
            try AIService.requestFingerprint(body: reordered, endpoint: endpoint)
        )
    }

    func testBackgroundRequestFingerprintChangesWithPaidWork() throws {
        let endpoint = try XCTUnwrap(URL(string: "https://api.openai.com/v1/responses"))
        let first = try AIService.requestFingerprint(body: ["input": "salmon"], endpoint: endpoint)
        let second = try AIService.requestFingerprint(body: ["input": "tuna"], endpoint: endpoint)

        XCTAssertNotEqual(first, second)
    }

    @MainActor
    func testRecipeEmbeddingRoundTripsAndRanksLocally() {
        let fish = RecipeRecord(payload: RecipePayload(title: "Lemon Salmon"))
        let cake = RecipeRecord(payload: RecipePayload(title: "Chocolate Cake"))
        fish.searchEmbedding = [1, 0, 0]
        cake.searchEmbedding = [0, 1, 0]

        XCTAssertEqual(fish.searchEmbedding, [1, 0, 0])
        XCTAssertEqual(
            RecipeSemanticIndex.rankedRecipes(queryEmbedding: [0.9, 0.1, 0], recipes: [cake, fish]).map(\.title),
            ["Lemon Salmon", "Chocolate Cake"]
        )
    }

    @MainActor
    func testRecipeEditInvalidatesSemanticIndex() {
        let recipe = RecipeRecord(payload: RecipePayload(title: "Soup"))
        let document = RecipeSemanticIndex.document(for: recipe)
        recipe.searchEmbedding = [0.5, 0.5]
        recipe.searchEmbeddingFingerprint = RecipeSemanticIndex.fingerprint(for: document)
        recipe.searchEmbeddingModel = "text-embedding-3-small"
        XCTAssertFalse(RecipeSemanticIndex.needsEmbedding(recipe, model: "text-embedding-3-small"))

        recipe.payload = RecipePayload(title: "Fish Soup")
        XCTAssertTrue(RecipeSemanticIndex.needsEmbedding(recipe, model: "text-embedding-3-small"))
        XCTAssertTrue(RecipeSemanticIndex.needsEmbedding(recipe, model: "another-model"))
    }

    private func kosherImport(
        sourceURL: String,
        imageURL: String = "https://images.kosher.com/uploads/recipe.jpg"
    ) -> KosherRecipeImport {
        KosherRecipeImport(
            sourceURL: sourceURL,
            imageURL: imageURL,
            author: "Author",
            recipe: RecipePayload(
                title: "Recipe",
                ingredients: [RecipeIngredient(name: "Chicken")],
                steps: [RecipeStep(text: "Cook the chicken.")]
            )
        )
    }
}
