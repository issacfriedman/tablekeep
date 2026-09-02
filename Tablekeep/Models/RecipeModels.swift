import Foundation
import SwiftData

enum RecipeCourse: String, Codable, CaseIterable, Identifiable {
    case breakfast = "Breakfast"
    case appetizer = "Appetizer"
    case main = "Main dish"
    case side = "Side dish"
    case soup = "Soup"
    case salad = "Salad"
    case snack = "Snack"
    case dessert = "Dessert"
    case drink = "Drink"
    case sauce = "Sauce or condiment"
    case bread = "Bread or baked good"
    case other = "Other"

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .breakfast: "sunrise.fill"
        case .appetizer, .snack: "takeoutbag.and.cup.and.straw.fill"
        case .main: "fork.knife"
        case .side, .salad: "leaf.fill"
        case .soup: "takeoutbag.and.cup.and.straw"
        case .dessert: "birthday.cake.fill"
        case .drink: "mug.fill"
        case .sauce: "drop.fill"
        case .bread: "basket.fill"
        case .other: "doc.text.fill"
        }
    }
}

enum FieldOrigin: String, Codable {
    case recognized
    case inferred
    case user
}

struct RecipeIngredient: Codable, Hashable, Identifiable {
    var id = UUID()
    var section = "Ingredients"
    var name = ""
    var canonicalName = ""
    var originalText = ""
    var quantity: Double?
    var upperQuantity: Double?
    var unit = ""
    var preparation = ""
    var isOptional = false
    var confidence = 1.0
    var isConfirmed = true
    var origin: FieldOrigin = .user
    var aliases: [String] = []

    var searchableText: String {
        ([name, canonicalName, originalText, preparation] + aliases).joined(separator: " ").lowercased()
    }
}

struct RecipeStep: Codable, Hashable, Identifiable {
    var id = UUID()
    var section = "Method"
    var text = ""
    var durationSeconds: Int?
    var temperature: String?
    var linkedIngredientNames: [String] = []
    var confidence = 1.0
    var isConfirmed = true
    var origin: FieldOrigin = .user
}

struct NutritionEstimate: Codable, Hashable {
    var calories = 0.0
    var totalFat = 0.0
    var saturatedFat = 0.0
    var carbohydrates = 0.0
    var fiber = 0.0
    var sugars = 0.0
    var protein = 0.0
    var sodium = 0.0
    var confidence = 0.0
    var ingredientInterpretations: [String] = []

    var isAvailable: Bool { calories > 0 && confidence > 0 }
}

struct AIInterpretation: Codable, Hashable, Identifiable {
    var id = UUID()
    var field = ""
    var sourceText = ""
    var interpretedAs = ""
    var alternatives: [String] = []
    var explanation = ""
    var confidence = 0.0
}

struct IngredientSubstitution: Codable, Hashable, Identifiable {
    var id = UUID()
    var ingredientName = ""
    var replacement = ""
    var ratio = ""
    var bestFor = ""
    var changes = ""
    var kosherImpact = ""
    var allergenWarning = ""
    var confidence = 0.0
}

enum RecipeAssistantRole: String, Codable {
    case user
    case assistant
}

struct RecipeAssistantMessage: Codable, Hashable, Identifiable {
    var id = UUID()
    var role: RecipeAssistantRole
    var text: String
    var createdAt = Date()
}

struct RecipePayload: Codable, Hashable {
    var schemaVersion = 2
    var title = "Untitled Recipe"
    var summary = ""
    var source = ""
    var originalServings: Double?
    var course: RecipeCourse = .other
    var prepMinutes: Int?
    var activeMinutes: Int?
    var cookMinutes: Int?
    var restingMinutes: Int?
    var totalMinutes: Int?
    var ingredients: [RecipeIngredient] = []
    var steps: [RecipeStep] = []
    var notes = ""
    var tags: [String] = []
    var allergens: [String] = []
    var dietaryAttributes: [String] = []
    var meatTypes: [String] = []
    var containsDairy: Bool?
    var containsMeat: Bool?
    var nutrition: NutritionEstimate?
    var originalRecognizedText = ""
    var inferredFields: [String] = []
    var omittedFields: [String] = []
    var interpretations: [AIInterpretation]?
    var substitutions: [IngredientSubstitution]?

    static var empty: RecipePayload { RecipePayload() }
}

struct KosherRecipeImport: Codable, Hashable, Identifiable {
    var sourceURL: String
    var imageURL: String
    var author: String
    var recipe: RecipePayload

    var id: String { sourceURL }

    var trustedSourceURL: URL? {
        guard let value = URL(string: sourceURL), value.scheme == "https",
              let host = value.host?.lowercased(),
              host == "kosher.com" || host == "www.kosher.com",
              value.path.hasPrefix("/recipe/") else { return nil }
        return value
    }

    var trustedImageURL: URL? {
        guard let value = URL(string: imageURL), value.scheme == "https",
              let host = value.host?.lowercased(),
              host == "kosher.com" || host.hasSuffix(".kosher.com") else { return nil }
        return value
    }

    var isImportable: Bool {
        trustedSourceURL != nil
            && !recipe.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !recipe.ingredients.isEmpty
            && !recipe.steps.isEmpty
    }

    var preparedPayload: RecipePayload {
        var result = recipe
        result.schemaVersion = RecipePayload.empty.schemaVersion
        result.source = trustedSourceURL?.absoluteString ?? sourceURL
        if !result.tags.contains(where: { $0.localizedCaseInsensitiveCompare("Kosher.com") == .orderedSame }) {
            result.tags.append("Kosher.com")
        }
        let cleanedAuthor = author.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanedAuthor.isEmpty {
            let attribution = "Source attribution: Recipe by \(cleanedAuthor) on Kosher.com."
            if !result.notes.localizedCaseInsensitiveContains(attribution) {
                result.notes = [result.notes.trimmingCharacters(in: .whitespacesAndNewlines), attribution]
                    .filter { !$0.isEmpty }
                    .joined(separator: "\n\n")
            }
        }
        return result
    }
}

struct RecipeSearchCandidate: Codable, Hashable, Sendable {
    var id: String
    var title: String
    var summary: String
    var totalMinutes: Int?
    var course: String
    var ingredients: [String]
    var tags: [String]
    var dietaryAttributes: [String]
    var allergens: [String]
    var containsDairy: Bool?
    var containsMeat: Bool?
}

struct AIRecipeRecommendation: Codable, Hashable, Identifiable, Sendable {
    var recipeID: String
    var reason: String
    var matchedConstraints: [String]
    var caveat: String

    var id: String { recipeID }
}

@Model
final class RecipeRecord {
    var id: UUID = UUID()
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var lastViewedAt: Date?
    var lastCookedAt: Date?
    var isFavorite = false
    var isDraft = false
    @Attribute(.externalStorage) var coverImageData: Data?
    @Attribute(.externalStorage) var generatedCoverImageData: Data?
    @Attribute(.externalStorage) var generatedStepImagesData: Data?
    @Attribute(.externalStorage) var additionalImagesData: Data?
    var assistantMessagesData: Data?
    var servingCountOverride: Double?
    var completedStepIDsData: Data?
    var searchEmbeddingData: Data?
    var searchEmbeddingFingerprint: String?
    var searchEmbeddingModel: String?
    var payloadData: Data = Data()

    init(payload: RecipePayload = .empty, images: [Data] = [], isDraft: Bool = false) {
        id = UUID()
        createdAt = Date()
        updatedAt = Date()
        self.isDraft = isDraft
        payloadData = Self.encode(payload)
        coverImageData = images.first
        additionalImagesData = Self.encode(Array(images.dropFirst()))
    }

    var payload: RecipePayload {
        get { Self.decode(RecipePayload.self, from: payloadData) ?? .empty }
        set {
            var oldSteps: [UUID: RecipeStep] = [:]
            for step in payload.steps { oldSteps[step.id] = step }
            if var images = Self.decode([String: Data].self, from: generatedStepImagesData ?? Data()) {
                let reusableIDs = Set(newValue.steps.compactMap { step -> String? in
                    guard let previous = oldSteps[step.id], previous.text == step.text,
                          previous.linkedIngredientNames == step.linkedIngredientNames else { return nil }
                    return step.id.uuidString
                })
                images = images.filter { reusableIDs.contains($0.key) }
                generatedStepImagesData = images.isEmpty ? nil : Self.encode(images)
            }
            payloadData = Self.encode(newValue)
            let validStepIDs = Set(newValue.steps.map(\.id))
            completedStepIDs = completedStepIDs.intersection(validStepIDs)
            updatedAt = Date()
        }
    }

    var images: [Data] {
        get {
            let more = Self.decode([Data].self, from: additionalImagesData ?? Data()) ?? []
            return coverImageData.map { [$0] + more } ?? more
        }
        set {
            coverImageData = newValue.first
            additionalImagesData = Self.encode(Array(newValue.dropFirst()))
            updatedAt = Date()
        }
    }

    var assistantMessages: [RecipeAssistantMessage] {
        get { Self.decode([RecipeAssistantMessage].self, from: assistantMessagesData ?? Data()) ?? [] }
        set {
            assistantMessagesData = Self.encode(Array(newValue.suffix(100)))
            updatedAt = Date()
        }
    }

    var activeServingCount: Double {
        servingCountOverride ?? payload.originalServings ?? 1
    }

    var completedStepIDs: Set<UUID> {
        get { Set(Self.decode([UUID].self, from: completedStepIDsData ?? Data()) ?? []) }
        set {
            completedStepIDsData = Self.encode(Array(newValue))
            updatedAt = Date()
        }
    }

    func isStepCompleted(_ stepID: UUID) -> Bool {
        completedStepIDs.contains(stepID)
    }

    func setStep(_ stepID: UUID, completed: Bool) {
        var values = completedStepIDs
        if completed { values.insert(stepID) } else { values.remove(stepID) }
        completedStepIDs = values
    }

    var generatedStepImages: [String: Data] {
        get { Self.decode([String: Data].self, from: generatedStepImagesData ?? Data()) ?? [:] }
        set {
            generatedStepImagesData = newValue.isEmpty ? nil : Self.encode(newValue)
            updatedAt = Date()
        }
    }

    func generatedImage(for stepID: UUID) -> Data? {
        generatedStepImages[stepID.uuidString]
    }

    func setGeneratedImage(_ data: Data?, for stepID: UUID) {
        var values = generatedStepImages
        values[stepID.uuidString] = data
        generatedStepImages = values
    }

    func removeGeneratedStepImages() {
        generatedStepImagesData = nil
        updatedAt = Date()
    }

    var searchEmbedding: [Float] {
        get {
            guard let data = searchEmbeddingData, data.count.isMultiple(of: MemoryLayout<UInt32>.size) else { return [] }
            return stride(from: 0, to: data.count, by: MemoryLayout<UInt32>.size).map { offset in
                let bits = data.withUnsafeBytes { raw in
                    raw.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
                }
                return Float(bitPattern: UInt32(littleEndian: bits))
            }
        }
        set {
            var data = Data(capacity: newValue.count * MemoryLayout<UInt32>.size)
            for value in newValue {
                var bits = value.bitPattern.littleEndian
                withUnsafeBytes(of: &bits) { data.append(contentsOf: $0) }
            }
            searchEmbeddingData = data
        }
    }

    var title: String { payload.title }
    var course: RecipeCourse { payload.course }
    var displayCoverImageData: Data? { generatedCoverImageData ?? coverImageData }
    var totalMinutes: Int? { payload.totalMinutes ?? combinedMinutes }
    var combinedMinutes: Int? {
        let values = [payload.prepMinutes, payload.cookMinutes, payload.restingMinutes].compactMap { $0 }
        return values.isEmpty ? nil : values.reduce(0, +)
    }

    private static func encode<T: Encodable>(_ value: T) -> Data {
        (try? JSONEncoder().encode(value)) ?? Data()
    }

    private static func decode<T: Decodable>(_ type: T.Type, from data: Data) -> T? {
        try? JSONDecoder().decode(type, from: data)
    }
}

@Model
final class RecipeCollection {
    var id: UUID = UUID()
    var name = "New Collection"
    var symbol = "books.vertical.fill"
    var createdAt: Date = Date()
    var recipeIDsData: Data = Data()

    init(name: String, symbol: String = "books.vertical.fill", recipeIDs: [UUID] = []) {
        self.name = name
        self.symbol = symbol
        recipeIDsData = (try? JSONEncoder().encode(recipeIDs)) ?? Data()
    }

    var recipeIDs: [UUID] {
        get { (try? JSONDecoder().decode([UUID].self, from: recipeIDsData)) ?? [] }
        set { recipeIDsData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }
}

struct SearchFilters: Equatable {
    var maxActiveMinutes: Int?
    var maxTotalMinutes: Int?
    var course: RecipeCourse?
    var dairy: InclusionFilter = .any
    var meat: InclusionFilter = .any
    var meatType = ""
    var dietaryTags: Set<String> = []
    var allergens: Set<String> = []
    var includedIngredients: [String] = []
    var excludedIngredients: [String] = []
    var favoritesOnly = false
    var recentlyCookedOnly = false

    var isEmpty: Bool { self == SearchFilters() }
    var count: Int {
        [maxActiveMinutes != nil, maxTotalMinutes != nil, course != nil, dairy != .any, meat != .any,
         !meatType.isEmpty, !dietaryTags.isEmpty, !allergens.isEmpty, !includedIngredients.isEmpty,
         !excludedIngredients.isEmpty, favoritesOnly, recentlyCookedOnly].filter { $0 }.count
    }
}

enum InclusionFilter: String, CaseIterable, Identifiable {
    case any = "Any"
    case contains = "Contains"
    case excludes = "Excludes"
    var id: String { rawValue }
}

struct DetectedIngredient: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var quantity: String = ""
    var confidence: Double = 1
    var isStaple = false
    var isConfirmed = true
}

struct RecipeMatch: Identifiable {
    let recipe: RecipeRecord
    let available: [String]
    let missingRequired: [String]
    let missingOptional: [String]
    let partial: [String]
    let substitutions: [String]
    let percentage: Int

    var id: UUID { recipe.id }
    var isReady: Bool { missingRequired.isEmpty }
    var isAlmostThere: Bool { missingRequired.count <= 2 && !isReady }
}
