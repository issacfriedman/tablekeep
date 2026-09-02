import Foundation
import SwiftData

struct CookingAssistantToolCall: Hashable, Sendable {
    let callID: String
    let name: String
    let arguments: String
}

struct CookingAssistantToolExchange: Sendable {
    let call: CookingAssistantToolCall
    let output: String
}

struct CookingAssistantTurn: Sendable {
    let text: String
    let calls: [CookingAssistantToolCall]
}

enum CookingAssistantTools {
    static let definitions: [[String: Any]] = [
        function(
            name: "start_timer",
            description: "Start a real Tablekeep kitchen timer for this recipe. Use the step number when the timer belongs to a recipe step.",
            properties: [
                "label": ["type": "string", "description": "Short timer label."],
                "duration_seconds": ["type": "integer", "minimum": 1, "maximum": 21_600],
                "step_number": ["type": ["integer", "null"], "description": "One-based recipe step number, or null for a general timer."]
            ],
            required: ["label", "duration_seconds", "step_number"]
        ),
        timerFunction(name: "pause_timer", description: "Pause a running Tablekeep timer."),
        timerFunction(name: "resume_timer", description: "Resume a paused Tablekeep timer."),
        timerFunction(name: "stop_timer", description: "Stop and remove a Tablekeep timer."),
        function(
            name: "set_servings",
            description: "Change the active serving count used to scale this recipe's ingredient quantities.",
            properties: [
                "servings": ["type": "number", "minimum": 1, "maximum": 50]
            ],
            required: ["servings"]
        ),
        function(
            name: "set_step_completed",
            description: "Mark or unmark one recipe step as completed.",
            properties: [
                "step_number": ["type": "integer", "minimum": 1],
                "completed": ["type": "boolean"]
            ],
            required: ["step_number", "completed"]
        ),
        function(
            name: "substitute_ingredient",
            description: "Apply an ingredient substitution to the saved recipe. Only use when the cook explicitly asks to change the recipe, not when they merely ask for substitution ideas.",
            properties: [
                "ingredient_number": ["type": "integer", "minimum": 1],
                "replacement_name": ["type": "string"],
                "replacement_quantity": ["type": ["number", "null"]],
                "replacement_upper_quantity": ["type": ["number", "null"]],
                "replacement_unit": ["type": "string"],
                "preparation": ["type": "string"],
                "reason": ["type": "string", "description": "Briefly explain the ratio and expected cooking effect."]
            ],
            required: ["ingredient_number", "replacement_name", "replacement_quantity", "replacement_upper_quantity", "replacement_unit", "preparation", "reason"]
        ),
        function(
            name: "update_ingredient",
            description: "Replace the editable fields of one existing ingredient in the saved recipe. Preserve values that the cook did not ask to change.",
            properties: [
                "ingredient_number": ["type": "integer", "minimum": 1],
                "name": ["type": "string"],
                "quantity": ["type": ["number", "null"]],
                "upper_quantity": ["type": ["number", "null"]],
                "unit": ["type": "string"],
                "preparation": ["type": "string"],
                "is_optional": ["type": "boolean"],
                "section": ["type": "string"]
            ],
            required: ["ingredient_number", "name", "quantity", "upper_quantity", "unit", "preparation", "is_optional", "section"]
        ),
        function(
            name: "add_ingredient",
            description: "Add a new ingredient to the saved recipe.",
            properties: [
                "name": ["type": "string"],
                "quantity": ["type": ["number", "null"]],
                "upper_quantity": ["type": ["number", "null"]],
                "unit": ["type": "string"],
                "preparation": ["type": "string"],
                "is_optional": ["type": "boolean"],
                "section": ["type": "string"]
            ],
            required: ["name", "quantity", "upper_quantity", "unit", "preparation", "is_optional", "section"]
        ),
        function(
            name: "remove_ingredient",
            description: "Remove an ingredient from the saved recipe. Only use after an unmistakable request to remove it.",
            properties: ["ingredient_number": ["type": "integer", "minimum": 1]],
            required: ["ingredient_number"]
        ),
        function(
            name: "update_recipe_field",
            description: "Change one saved recipe detail. Supply the appropriate string or number value, or set clear_value true for an optional field.",
            properties: [
                "field": [
                    "type": "string",
                    "enum": ["title", "summary", "source", "original_servings", "course", "prep_minutes", "active_minutes", "cook_minutes", "resting_minutes", "total_minutes", "notes"]
                ],
                "string_value": ["type": ["string", "null"]],
                "number_value": ["type": ["number", "null"]],
                "clear_value": ["type": "boolean"]
            ],
            required: ["field", "string_value", "number_value", "clear_value"]
        ),
        function(
            name: "update_step",
            description: "Replace the editable fields of one recipe step. Preserve values the cook did not ask to change.",
            properties: [
                "step_number": ["type": "integer", "minimum": 1],
                "text": ["type": "string"],
                "duration_seconds": ["type": ["integer", "null"], "minimum": 1],
                "temperature": ["type": ["string", "null"]],
                "section": ["type": "string"],
                "linked_ingredient_numbers": ["type": "array", "items": ["type": "integer", "minimum": 1]]
            ],
            required: ["step_number", "text", "duration_seconds", "temperature", "section", "linked_ingredient_numbers"]
        ),
        function(
            name: "add_step",
            description: "Add a new step to the saved recipe, optionally at a one-based position. Use null to append it.",
            properties: [
                "position": ["type": ["integer", "null"], "minimum": 1],
                "text": ["type": "string"],
                "duration_seconds": ["type": ["integer", "null"], "minimum": 1],
                "temperature": ["type": ["string", "null"]],
                "section": ["type": "string"],
                "linked_ingredient_numbers": ["type": "array", "items": ["type": "integer", "minimum": 1]]
            ],
            required: ["position", "text", "duration_seconds", "temperature", "section", "linked_ingredient_numbers"]
        ),
        function(
            name: "remove_step",
            description: "Remove a step from the saved recipe. Only use after an unmistakable request to remove it.",
            properties: ["step_number": ["type": "integer", "minimum": 1]],
            required: ["step_number"]
        )
    ]

    static let realtimeDefinitions: [[String: Any]] = definitions.map {
        var definition = $0
        definition.removeValue(forKey: "strict")
        return definition
    }

    static func calls(from response: [String: Any]) -> [CookingAssistantToolCall] {
        guard let output = response["output"] as? [[String: Any]] else { return [] }
        return output.compactMap { item in
            guard item["type"] as? String == "function_call",
                  let callID = item["call_id"] as? String,
                  let name = item["name"] as? String,
                  let arguments = item["arguments"] as? String else { return nil }
            return CookingAssistantToolCall(callID: callID, name: name, arguments: arguments)
        }
    }

    static func call(fromRealtimeEvent event: [String: Any]) -> CookingAssistantToolCall? {
        guard event["type"] as? String == "response.function_call_arguments.done",
              let callID = event["call_id"] as? String,
              let name = event["name"] as? String,
              let arguments = event["arguments"] as? String else { return nil }
        return CookingAssistantToolCall(callID: callID, name: name, arguments: arguments)
    }

    private static func timerFunction(name: String, description: String) -> [String: Any] {
        function(
            name: name,
            description: description,
            properties: [
                "timer_id": ["type": ["string", "null"], "description": "Exact timer UUID when known, otherwise null."],
                "timer_label": ["type": ["string", "null"], "description": "Timer label or a distinctive part of it when known, otherwise null."]
            ],
            required: ["timer_id", "timer_label"]
        )
    }

    private static func function(
        name: String,
        description: String,
        properties: [String: Any],
        required: [String]
    ) -> [String: Any] {
        [
            "type": "function",
            "name": name,
            "description": description,
            "parameters": [
                "type": "object",
                "properties": properties,
                "required": required,
                "additionalProperties": false
            ],
            "strict": true
        ]
    }
}

@MainActor
struct CookingAssistantToolExecutor {
    let recipe: RecipeRecord
    let timerManager: TimerManager
    let modelContext: ModelContext

    func execute(_ call: CookingAssistantToolCall) async -> String {
        guard let data = call.arguments.data(using: .utf8),
              let arguments = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return result(success: false, message: "The tool arguments were not valid JSON.")
        }

        switch call.name {
        case "start_timer":
            guard let duration = number(arguments["duration_seconds"]), duration >= 1, duration <= 21_600 else {
                return result(success: false, message: "Choose a timer duration between 1 second and 6 hours.")
            }
            let requestedStep = integer(arguments["step_number"])
            let step: RecipeStep?
            if let requestedStep {
                guard recipe.payload.steps.indices.contains(requestedStep - 1) else {
                    return result(success: false, message: "Step \(requestedStep) does not exist in this recipe.")
                }
                step = recipe.payload.steps[requestedStep - 1]
            } else {
                step = nil
            }
            let suppliedLabel = arguments["label"] as? String ?? ""
            let label = suppliedLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            let effectiveLabel = label.isEmpty ? step.map { String($0.text.prefix(36)) } ?? "Kitchen timer" : label
            if let step, timerManager.timers.contains(where: { $0.recipeID == recipe.id && $0.stepID == step.id }) {
                return result(success: false, message: "That step already has a timer. Pause, resume, or stop the existing timer instead.")
            }
            await timerManager.start(label: effectiveLabel, duration: duration, recipeID: recipe.id, stepID: step?.id)
            guard let timer = timerManager.timers.last(where: { $0.recipeID == recipe.id && $0.label == effectiveLabel }) else {
                return result(success: false, message: "The timer could not be started.")
            }
            return result(success: true, message: "Started \(effectiveLabel) for \(Int(duration)) seconds.", values: ["timer_id": timer.id.uuidString])

        case "pause_timer", "resume_timer", "stop_timer":
            guard let timer = resolveTimer(arguments) else {
                return result(success: false, message: "I could not identify a matching active timer for this recipe. Ask which timer to use.")
            }
            if call.name == "pause_timer" {
                guard timer.pausedRemaining == nil, timer.isRunning else {
                    return result(success: false, message: "\(timer.label) is not currently running.")
                }
                timerManager.pause(timer.id)
                return result(success: true, message: "Paused \(timer.label) with \(Int(timerManager.timers.first(where: { $0.id == timer.id })?.pausedRemaining ?? 0)) seconds remaining.")
            }
            if call.name == "resume_timer" {
                guard timer.pausedRemaining != nil else {
                    return result(success: false, message: "\(timer.label) is not paused.")
                }
                await timerManager.resume(timer.id)
                return result(success: true, message: "Resumed \(timer.label).")
            }
            timerManager.cancel(timer.id)
            return result(success: true, message: "Stopped \(timer.label).")

        case "set_servings":
            guard recipe.payload.originalServings != nil else {
                return result(success: false, message: "This recipe has no original yield, so ingredient quantities cannot be scaled safely.")
            }
            guard let servings = number(arguments["servings"]), servings >= 1, servings <= 50 else {
                return result(success: false, message: "Serving count must be between 1 and 50.")
            }
            recipe.servingCountOverride = servings
            save()
            return result(success: true, message: "Changed the active yield to \(KitchenQuantityFormatter.friendly(servings)) servings.")

        case "set_step_completed":
            guard let stepNumber = integer(arguments["step_number"]),
                  recipe.payload.steps.indices.contains(stepNumber - 1),
                  let completed = arguments["completed"] as? Bool else {
                return result(success: false, message: "Choose an existing step and whether it is completed.")
            }
            let step = recipe.payload.steps[stepNumber - 1]
            recipe.setStep(step.id, completed: completed)
            save()
            return result(success: true, message: "Marked step \(stepNumber) as \(completed ? "completed" : "not completed").")

        case "substitute_ingredient":
            guard let ingredientIndex = existingIndex(arguments["ingredient_number"], count: recipe.payload.ingredients.count),
                  let replacement = nonempty(arguments["replacement_name"] as? String) else {
                return result(success: false, message: "Choose an existing ingredient and a replacement name.")
            }
            var payload = recipe.payload
            let old = payload.ingredients[ingredientIndex]
            var updated = old
            updated.name = replacement
            updated.canonicalName = replacement.lowercased()
            updated.quantity = number(arguments["replacement_quantity"])
            updated.upperQuantity = number(arguments["replacement_upper_quantity"])
            updated.unit = arguments["replacement_unit"] as? String ?? ""
            updated.preparation = arguments["preparation"] as? String ?? ""
            updated.origin = .user
            updated.confidence = 1
            updated.isConfirmed = true
            updated.aliases = Array(Set(updated.aliases + [old.name, old.canonicalName].filter { !$0.isEmpty })).sorted()
            payload.ingredients[ingredientIndex] = updated
            replaceLinkedIngredient(old, with: replacement, in: &payload)
            payload.substitutions = payload.substitutions?.filter {
                $0.ingredientName.caseInsensitiveCompare(old.name) != .orderedSame
            }
            invalidateDerivedFoodAnalysis(in: &payload)
            recipe.payload = payload
            save()
            let reason = nonempty(arguments["reason"] as? String).map { " \($0)" } ?? ""
            return result(success: true, message: "Replaced \(old.name) with \(replacement) in the saved recipe.\(reason) Nutrition and dietary analysis must be regenerated or verified.")

        case "update_ingredient":
            guard let ingredientIndex = existingIndex(arguments["ingredient_number"], count: recipe.payload.ingredients.count),
                  let name = nonempty(arguments["name"] as? String),
                  let isOptional = arguments["is_optional"] as? Bool else {
                return result(success: false, message: "Choose an existing ingredient and provide its complete updated fields.")
            }
            var payload = recipe.payload
            let old = payload.ingredients[ingredientIndex]
            var updated = old
            updated.name = name
            updated.canonicalName = name.lowercased()
            updated.quantity = number(arguments["quantity"])
            updated.upperQuantity = number(arguments["upper_quantity"])
            updated.unit = arguments["unit"] as? String ?? ""
            updated.preparation = arguments["preparation"] as? String ?? ""
            updated.isOptional = isOptional
            updated.section = nonempty(arguments["section"] as? String) ?? old.section
            updated.origin = .user
            updated.confidence = 1
            updated.isConfirmed = true
            if name.caseInsensitiveCompare(old.name) != .orderedSame {
                updated.aliases = Array(Set(updated.aliases + [old.name, old.canonicalName].filter { !$0.isEmpty })).sorted()
                replaceLinkedIngredient(old, with: name, in: &payload)
            }
            payload.ingredients[ingredientIndex] = updated
            invalidateDerivedFoodAnalysis(in: &payload)
            recipe.payload = payload
            save()
            return result(success: true, message: "Updated ingredient \(ingredientIndex + 1), \(name). Nutrition and dietary analysis must be regenerated or verified.")

        case "add_ingredient":
            guard let name = nonempty(arguments["name"] as? String),
                  let isOptional = arguments["is_optional"] as? Bool else {
                return result(success: false, message: "Provide a name and complete fields for the new ingredient.")
            }
            var payload = recipe.payload
            let ingredient = RecipeIngredient(
                section: nonempty(arguments["section"] as? String) ?? "Ingredients",
                name: name,
                canonicalName: name.lowercased(),
                originalText: "Added by cook: \(name)",
                quantity: number(arguments["quantity"]),
                upperQuantity: number(arguments["upper_quantity"]),
                unit: arguments["unit"] as? String ?? "",
                preparation: arguments["preparation"] as? String ?? "",
                isOptional: isOptional,
                confidence: 1,
                isConfirmed: true,
                origin: .user
            )
            payload.ingredients.append(ingredient)
            invalidateDerivedFoodAnalysis(in: &payload)
            recipe.payload = payload
            save()
            return result(success: true, message: "Added \(name) as ingredient \(payload.ingredients.count). Nutrition and dietary analysis must be regenerated or verified.")

        case "remove_ingredient":
            guard let ingredientIndex = existingIndex(arguments["ingredient_number"], count: recipe.payload.ingredients.count) else {
                return result(success: false, message: "That ingredient number does not exist.")
            }
            var payload = recipe.payload
            let removed = payload.ingredients.remove(at: ingredientIndex)
            removeLinkedIngredient(removed, from: &payload)
            invalidateDerivedFoodAnalysis(in: &payload)
            recipe.payload = payload
            save()
            return result(success: true, message: "Removed \(removed.name) from the saved recipe. Nutrition and dietary analysis must be regenerated or verified.")

        case "update_recipe_field":
            return updateRecipeField(arguments)

        case "update_step":
            guard let stepIndex = existingIndex(arguments["step_number"], count: recipe.payload.steps.count),
                  let text = nonempty(arguments["text"] as? String),
                  let linkedNames = linkedIngredientNames(from: arguments["linked_ingredient_numbers"]) else {
                return result(success: false, message: "Choose an existing step and provide valid complete step fields.")
            }
            var payload = recipe.payload
            var step = payload.steps[stepIndex]
            step.text = text
            step.durationSeconds = integer(arguments["duration_seconds"])
            step.temperature = nullableString(arguments["temperature"])
            step.section = nonempty(arguments["section"] as? String) ?? step.section
            step.linkedIngredientNames = linkedNames
            step.origin = .user
            step.confidence = 1
            step.isConfirmed = true
            payload.steps[stepIndex] = step
            recipe.payload = payload
            save()
            return result(success: true, message: "Updated step \(stepIndex + 1).")

        case "add_step":
            guard let text = nonempty(arguments["text"] as? String),
                  let linkedNames = linkedIngredientNames(from: arguments["linked_ingredient_numbers"]) else {
                return result(success: false, message: "Provide valid complete fields for the new step.")
            }
            var payload = recipe.payload
            let insertionIndex: Int
            if let requestedPosition = integer(arguments["position"]) {
                guard (1...(payload.steps.count + 1)).contains(requestedPosition) else {
                    return result(success: false, message: "The new step position must be between 1 and \(payload.steps.count + 1).")
                }
                insertionIndex = requestedPosition - 1
            } else {
                insertionIndex = payload.steps.count
            }
            let step = RecipeStep(
                section: nonempty(arguments["section"] as? String) ?? "Method",
                text: text,
                durationSeconds: integer(arguments["duration_seconds"]),
                temperature: nullableString(arguments["temperature"]),
                linkedIngredientNames: linkedNames,
                confidence: 1,
                isConfirmed: true,
                origin: .user
            )
            payload.steps.insert(step, at: insertionIndex)
            recipe.payload = payload
            save()
            return result(success: true, message: "Added the new instruction as step \(insertionIndex + 1).")

        case "remove_step":
            guard let stepIndex = existingIndex(arguments["step_number"], count: recipe.payload.steps.count) else {
                return result(success: false, message: "That step number does not exist.")
            }
            var payload = recipe.payload
            let removed = payload.steps.remove(at: stepIndex)
            timerManager.timers.filter { $0.recipeID == recipe.id && $0.stepID == removed.id }.forEach {
                timerManager.cancel($0.id)
            }
            recipe.payload = payload
            save()
            return result(success: true, message: "Removed step \(stepIndex + 1) from the saved recipe.")

        default:
            return result(success: false, message: "Tablekeep does not support the requested tool.")
        }
    }

    private func resolveTimer(_ arguments: [String: Any]) -> KitchenTimer? {
        let recipeTimers = timerManager.timers.filter { $0.recipeID == recipe.id }
        if let value = arguments["timer_id"] as? String,
           let id = UUID(uuidString: value),
           let timer = recipeTimers.first(where: { $0.id == id }) {
            return timer
        }
        if let label = arguments["timer_label"] as? String {
            let cleaned = label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !cleaned.isEmpty {
                let matches = recipeTimers.filter { $0.label.lowercased().contains(cleaned) }
                if matches.count == 1 { return matches[0] }
            }
        }
        return recipeTimers.count == 1 ? recipeTimers[0] : nil
    }

    private func updateRecipeField(_ arguments: [String: Any]) -> String {
        guard let field = arguments["field"] as? String,
              let clearValue = arguments["clear_value"] as? Bool else {
            return result(success: false, message: "The recipe field change was incomplete.")
        }
        let stringValue = nullableString(arguments["string_value"])
        let numberValue = number(arguments["number_value"])
        var payload = recipe.payload

        switch field {
        case "title":
            guard !clearValue, let value = nonempty(stringValue) else { return result(success: false, message: "A recipe title cannot be empty.") }
            payload.title = value
        case "summary": payload.summary = clearValue ? "" : (stringValue ?? payload.summary)
        case "source": payload.source = clearValue ? "" : (stringValue ?? payload.source)
        case "notes": payload.notes = clearValue ? "" : (stringValue ?? payload.notes)
        case "course":
            guard !clearValue, let value = stringValue,
                  let course = RecipeCourse.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(value) == .orderedSame }) else {
                return result(success: false, message: "Choose a valid recipe course.")
            }
            payload.course = course
        case "original_servings":
            if clearValue {
                payload.originalServings = nil
                recipe.servingCountOverride = nil
            } else {
                guard let value = numberValue, value >= 1, value <= 50 else { return result(success: false, message: "Original servings must be between 1 and 50.") }
                payload.originalServings = value
                recipe.servingCountOverride = value
            }
            payload.nutrition = nil
        case "prep_minutes", "active_minutes", "cook_minutes", "resting_minutes", "total_minutes":
            let value: Int?
            if clearValue { value = nil }
            else {
                guard let supplied = numberValue, supplied >= 0, supplied <= 10_080 else { return result(success: false, message: "Minutes must be between 0 and 10,080.") }
                value = Int(supplied.rounded())
            }
            switch field {
            case "prep_minutes": payload.prepMinutes = value
            case "active_minutes": payload.activeMinutes = value
            case "cook_minutes": payload.cookMinutes = value
            case "resting_minutes": payload.restingMinutes = value
            default: payload.totalMinutes = value
            }
        default:
            return result(success: false, message: "That recipe field is not editable by the assistant.")
        }

        recipe.payload = payload
        save()
        return result(success: true, message: "Updated the recipe's \(field.replacingOccurrences(of: "_", with: " ")).")
    }

    private func existingIndex(_ value: Any?, count: Int) -> Int? {
        guard let number = integer(value), number >= 1, number <= count else { return nil }
        return number - 1
    }

    private func linkedIngredientNames(from value: Any?) -> [String]? {
        guard let values = value as? [NSNumber] else { return nil }
        let ingredients = recipe.payload.ingredients
        var names: [String] = []
        for value in values {
            let index = value.intValue - 1
            guard ingredients.indices.contains(index) else { return nil }
            names.append(ingredients[index].name)
        }
        return names
    }

    private func replaceLinkedIngredient(_ ingredient: RecipeIngredient, with replacement: String, in payload: inout RecipePayload) {
        let oldNames = Set(([ingredient.name, ingredient.canonicalName] + ingredient.aliases).map { $0.lowercased() })
        for index in payload.steps.indices {
            payload.steps[index].linkedIngredientNames = payload.steps[index].linkedIngredientNames.map {
                oldNames.contains($0.lowercased()) ? replacement : $0
            }
        }
    }

    private func removeLinkedIngredient(_ ingredient: RecipeIngredient, from payload: inout RecipePayload) {
        let oldNames = Set(([ingredient.name, ingredient.canonicalName] + ingredient.aliases).map { $0.lowercased() })
        for index in payload.steps.indices {
            payload.steps[index].linkedIngredientNames.removeAll { oldNames.contains($0.lowercased()) }
        }
    }

    private func invalidateDerivedFoodAnalysis(in payload: inout RecipePayload) {
        payload.nutrition = nil
        payload.containsDairy = nil
        payload.containsMeat = nil
        payload.meatTypes = []
        payload.dietaryAttributes = []
        payload.allergens = []
    }

    private func nullableString(_ value: Any?) -> String? {
        guard !(value is NSNull) else { return nil }
        return value as? String
    }

    private func nonempty(_ value: String?) -> String? {
        let cleaned = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return cleaned.isEmpty ? nil : cleaned
    }

    private func number(_ value: Any?) -> Double? {
        (value as? NSNumber)?.doubleValue
    }

    private func integer(_ value: Any?) -> Int? {
        guard !(value is NSNull), let number = value as? NSNumber else { return nil }
        return number.intValue
    }

    private func save() {
        try? modelContext.save()
    }

    private func result(success: Bool, message: String, values: [String: Any] = [:]) -> String {
        var object = values
        object["success"] = success
        object["message"] = message
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let value = String(data: data, encoding: .utf8) else { return message }
        return value
    }
}
