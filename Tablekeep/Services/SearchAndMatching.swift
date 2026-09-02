import Foundation
import CryptoKit

enum RecipeSemanticIndex {
    static func document(for recipe: RecipeRecord) -> String {
        let payload = recipe.payload
        let ingredients = payload.ingredients.map { ingredient in
            [ingredient.name, ingredient.canonicalName, ingredient.preparation]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
        }.joined(separator: ", ")
        return [
            "Title: \(payload.title)",
            "Summary: \(payload.summary)",
            "Course: \(payload.course.rawValue)",
            "Time: \(recipe.totalMinutes.map(String.init) ?? "unknown") minutes",
            "Ingredients: \(ingredients)",
            "Tags: \(payload.tags.joined(separator: ", "))",
            "Dietary: \(payload.dietaryAttributes.joined(separator: ", "))",
            "Allergens: \(payload.allergens.joined(separator: ", "))",
            "Notes: \(payload.notes)"
        ].joined(separator: "\n")
    }

    static func fingerprint(for document: String) -> String {
        SHA256.hash(data: Data(document.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func needsEmbedding(_ recipe: RecipeRecord, model: String) -> Bool {
        let document = document(for: recipe)
        return recipe.searchEmbedding.isEmpty || recipe.searchEmbeddingFingerprint != fingerprint(for: document) || recipe.searchEmbeddingModel != model
    }

    static func candidate(for recipe: RecipeRecord) -> RecipeSearchCandidate {
        let payload = recipe.payload
        return RecipeSearchCandidate(
            id: recipe.id.uuidString,
            title: payload.title,
            summary: payload.summary,
            totalMinutes: recipe.totalMinutes,
            course: payload.course.rawValue,
            ingredients: payload.ingredients.map(\.name),
            tags: payload.tags,
            dietaryAttributes: payload.dietaryAttributes,
            allergens: payload.allergens,
            containsDairy: payload.containsDairy,
            containsMeat: payload.containsMeat
        )
    }

    static func rankedRecipes(queryEmbedding: [Float], recipes: [RecipeRecord], limit: Int = 20) -> [RecipeRecord] {
        recipes.compactMap { recipe -> (RecipeRecord, Float)? in
            let score = cosineSimilarity(queryEmbedding, recipe.searchEmbedding)
            return score.isFinite ? (recipe, score) : nil
        }
        .sorted { $0.1 > $1.1 }
        .prefix(limit)
        .map(\.0)
    }

    static func cosineSimilarity(_ lhs: [Float], _ rhs: [Float]) -> Float {
        guard !lhs.isEmpty, lhs.count == rhs.count else { return -.infinity }
        var dot: Float = 0
        var leftMagnitude: Float = 0
        var rightMagnitude: Float = 0
        for index in lhs.indices {
            dot += lhs[index] * rhs[index]
            leftMagnitude += lhs[index] * lhs[index]
            rightMagnitude += rhs[index] * rhs[index]
        }
        let denominator = sqrt(leftMagnitude) * sqrt(rightMagnitude)
        return denominator > 0 ? dot / denominator : -.infinity
    }
}

enum RecipeSearchEngine {
    static func matches(_ recipe: RecipeRecord, query: String, filters: SearchFilters, collectionNames: [String] = []) -> Bool {
        let payload = recipe.payload
        let haystack = ([payload.title, payload.summary, payload.source, payload.notes, payload.course.rawValue]
            + payload.tags + payload.ingredients.map(\.searchableText) + collectionNames).joined(separator: " ").lowercased()
        let terms = query.lowercased().split(separator: " ").map(String.init)
        guard terms.allSatisfy({ haystack.contains($0) }) else { return false }
        if let max = filters.maxActiveMinutes, let time = payload.activeMinutes, time > max { return false }
        if let max = filters.maxTotalMinutes, let time = recipe.totalMinutes, time > max { return false }
        if let course = filters.course, payload.course != course { return false }
        if filters.dairy == .contains && payload.containsDairy != true { return false }
        if filters.dairy == .excludes && payload.containsDairy != false { return false }
        if filters.meat == .contains && payload.containsMeat != true { return false }
        if filters.meat == .excludes && payload.containsMeat != false { return false }
        if !filters.meatType.isEmpty && !payload.meatTypes.contains(where: { $0.localizedCaseInsensitiveContains(filters.meatType) }) { return false }
        if !filters.dietaryTags.isSubset(of: Set(payload.dietaryAttributes)) { return false }
        if !filters.allergens.isEmpty && filters.allergens.isDisjoint(with: Set(payload.allergens)) { return false }
        if !filters.includedIngredients.allSatisfy({ wanted in payload.ingredients.contains(where: { $0.searchableText.contains(wanted.lowercased()) }) }) { return false }
        if filters.excludedIngredients.contains(where: { excluded in payload.ingredients.contains(where: { $0.searchableText.contains(excluded.lowercased()) }) }) { return false }
        if filters.favoritesOnly && !recipe.isFavorite { return false }
        if filters.recentlyCookedOnly && recipe.lastCookedAt == nil { return false }
        return true
    }
}

enum DuplicateDetector {
    static func likelyDuplicate(for payload: RecipePayload, images: [Data], among recipes: [RecipeRecord]) -> RecipeRecord? {
        let title = normalized(payload.title)
        let ingredients = Set(payload.ingredients.map { IngredientMatcher.canonical($0.canonicalName.isEmpty ? $0.name : $0.canonicalName) })
        return recipes.first { candidate in
            if normalized(candidate.title) == title && !title.isEmpty { return true }
            if let first = images.first, candidate.coverImageData == first { return true }
            let other = Set(candidate.payload.ingredients.map { IngredientMatcher.canonical($0.canonicalName.isEmpty ? $0.name : $0.canonicalName) })
            guard ingredients.count >= 3, other.count >= 3 else { return false }
            let union = ingredients.union(other).count
            return union > 0 && Double(ingredients.intersection(other).count) / Double(union) >= 0.8
        }
    }

    private static func normalized(_ value: String) -> String {
        value.lowercased().replacingOccurrences(of: "[^a-z0-9]", with: "", options: .regularExpression)
    }
}

enum IngredientMatcher {
    private static let aliases: [String: String] = [
        "scallions": "green onion", "green onions": "green onion", "spring onion": "green onion",
        "capsicum": "bell pepper", "red pepper": "bell pepper", "yellow pepper": "bell pepper",
        "chicken breasts": "chicken", "chicken breast": "chicken", "boneless chicken": "chicken",
        "garbanzo beans": "chickpea", "garbanzos": "chickpea", "chickpeas": "chickpea",
        "all purpose flour": "flour", "plain flour": "flour", "eggs": "egg", "tomatoes": "tomato",
        "potatoes": "potato", "carrots": "carrot", "onions": "onion"
    ]
    private static let staples = Set(["salt", "black pepper", "pepper", "water", "oil", "olive oil"])

    static func canonical(_ raw: String) -> String {
        var value = raw.lowercased().folding(options: .diacriticInsensitive, locale: .current)
        value = value.replacingOccurrences(of: "[^a-z0-9 ]", with: "", options: .regularExpression)
        value = value.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        return aliases[value] ?? value
    }

    static func rank(recipes: [RecipeRecord], available: [DetectedIngredient], householdStaples: [String]) -> [RecipeMatch] {
        let availableNames = Set(available.filter(\.isConfirmed).map { canonical($0.name) })
        let stapleNames = Set(householdStaples.map(canonical)).union(staples)
        return recipes.map { recipe in
            var found: [String] = []
            var missing: [String] = []
            var optional: [String] = []
            var partial: [String] = []
            var substitutions: [String] = []
            let ingredients = recipe.payload.ingredients
            for ingredient in ingredients {
                let wanted = canonical(ingredient.canonicalName.isEmpty ? ingredient.name : ingredient.canonicalName)
                if availableNames.contains(wanted) || stapleNames.contains(wanted) || ingredient.aliases.map(canonical).contains(where: availableNames.contains) {
                    found.append(ingredient.name)
                } else if let broad = availableNames.first(where: { candidate in isPartialMatch(candidate, wanted) }), !broad.isEmpty {
                    partial.append(ingredient.name)
                } else if ingredient.isOptional {
                    optional.append(ingredient.name)
                } else {
                    missing.append(ingredient.name)
                    if let suggestion = substitution(for: wanted, available: availableNames) { substitutions.append("Use \(suggestion) for \(ingredient.name)") }
                }
            }
            let requiredCount = max(1, ingredients.filter { !$0.isOptional }.count)
            let matchedWeight = Double(found.count) + (Double(partial.count) * 0.5)
            let coverage = matchedWeight / Double(requiredCount)
            let score = Int(coverage * 100.0)
            return RecipeMatch(recipe: recipe, available: found, missingRequired: missing, missingOptional: optional, partial: partial, substitutions: substitutions, percentage: min(100, score))
        }.sorted {
            if $0.isReady != $1.isReady { return $0.isReady }
            if $0.missingRequired.count != $1.missingRequired.count { return $0.missingRequired.count < $1.missingRequired.count }
            if $0.percentage != $1.percentage { return $0.percentage > $1.percentage }
            if $0.recipe.isFavorite != $1.recipe.isFavorite { return $0.recipe.isFavorite }
            return ($0.recipe.lastCookedAt ?? .distantPast) > ($1.recipe.lastCookedAt ?? .distantPast)
        }
    }

    private static func substitution(for wanted: String, available: Set<String>) -> String? {
        let options: [String: [String]] = [
            "butter": ["oil", "margarine"], "milk": ["oat milk", "soy milk"],
            "sour cream": ["plain yogurt", "greek yogurt"], "lemon": ["lime"],
            "brown sugar": ["white sugar"], "egg": ["flax egg"]
        ]
        return options[wanted]?.first(where: available.contains)
    }

    private static func isPartialMatch(_ candidate: String, _ wanted: String) -> Bool {
        let distinctMilks = ["coconut milk", "oat milk", "soy milk", "almond milk"]
        if wanted == "milk" && distinctMilks.contains(candidate) { return false }
        if candidate == "milk" && distinctMilks.contains(wanted) { return false }
        return candidate.contains(wanted) || wanted.contains(candidate)
    }
}
