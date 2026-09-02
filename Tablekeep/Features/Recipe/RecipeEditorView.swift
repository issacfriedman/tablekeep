import SwiftUI
import SwiftData
import PhotosUI

struct RecipeEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSettings.self) private var settings
    @Query private var allRecipes: [RecipeRecord]
    @State private var draft: RecipePayload
    @State private var images: [Data]
    @State private var saveAsDraft = false
    @State private var duplicate: RecipeRecord?
    @State private var validationMessage: String?
    @State private var retryMessage: String?
    @State private var isRetrying = false
    @State private var photoItems: [PhotosPickerItem] = []
    private let existing: RecipeRecord?
    private let onSave: (() -> Void)?

    init(initialPayload: RecipePayload, initialImages: [Data], onSave: (() -> Void)? = nil) {
        _draft = State(initialValue: initialPayload)
        _images = State(initialValue: initialImages)
        existing = nil
        self.onSave = onSave
    }

    init(recipe: RecipeRecord, initialSaveAsDraft: Bool? = nil, onSave: (() -> Void)? = nil) {
        _draft = State(initialValue: recipe.payload)
        _images = State(initialValue: recipe.images)
        _saveAsDraft = State(initialValue: initialSaveAsDraft ?? recipe.isDraft)
        existing = recipe
        self.onSave = onSave
    }

    var body: some View {
        Form {
            sourceImages
            Section("Recipe") {
                TextField("Title", text: $draft.title).font(.headline)
                TextField("Description", text: $draft.summary, axis: .vertical)
                TextField("Author or source", text: $draft.source)
                HStack { Text("Servings"); Spacer(); TextField("Unknown", value: $draft.originalServings, format: .number).multilineTextAlignment(.trailing).keyboardType(.decimalPad).frame(width: 100) }
                Picker("Course", selection: $draft.course) { ForEach(RecipeCourse.allCases) { Text($0.rawValue).tag($0) } }
            }
            Section("Time in minutes") {
                timeField("Prep", value: $draft.prepMinutes)
                timeField("Active", value: $draft.activeMinutes)
                timeField("Cook", value: $draft.cookMinutes)
                timeField("Rest or chill", value: $draft.restingMinutes)
                timeField("Total", value: $draft.totalMinutes)
            }
            ingredientsEditor
            stepsEditor
            Section("Classification") {
                TextField("Tags, comma separated", text: stringArrayBinding($draft.tags))
                TextField("Dietary attributes", text: stringArrayBinding($draft.dietaryAttributes))
                TextField("Likely allergens", text: stringArrayBinding($draft.allergens))
                Picker("Contains dairy", selection: optionalBoolBinding($draft.containsDairy)) { Text("Unknown").tag(-1); Text("No").tag(0); Text("Yes").tag(1) }
                Picker("Contains meat", selection: optionalBoolBinding($draft.containsMeat)) { Text("Unknown").tag(-1); Text("No").tag(0); Text("Yes").tag(1) }
                TextField("Intentionally omitted fields", text: stringArrayBinding($draft.omittedFields))
            }
            nutritionEditor
            Section("Notes") { TextField("Notes", text: $draft.notes, axis: .vertical).lineLimit(3...8) }
            aiReviewSections
            if !draft.originalRecognizedText.isEmpty {
                Section("AI transcription of the card") { Text(draft.originalRecognizedText).font(.footnote).textSelection(.enabled) }
            }
            Section { Toggle("Save as incomplete draft", isOn: $saveAsDraft) }
        }
        .navigationTitle(existing == nil ? "Review Recipe" : "Edit Recipe")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.fontWeight(.semibold).accessibilityIdentifier("saveRecipeButton") }
            if existing != nil && !images.isEmpty {
                ToolbarItem(placement: .secondaryAction) { Button { Task { await retryExtraction() } } label: { Label(isRetrying ? "Retrying…" : "Retry extraction", systemImage: "arrow.clockwise") }.disabled(isRetrying) }
            }
            ToolbarItem(placement: .keyboard) { Spacer(); Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } }
        }
        .alert("Possible Duplicate", isPresented: Binding(get: { duplicate != nil }, set: { if !$0 { duplicate = nil } })) {
            Button("Replace existing", role: .destructive) { if let duplicate { commit(replacing: duplicate) } }
            Button("Save another copy") { commit(replacing: nil) }
            Button("Cancel", role: .cancel) {}
        } message: { Text("A recipe with this title already exists. Compare the source and ingredients before replacing it.") }
        .alert("Recipe needs attention", isPresented: Binding(get: { validationMessage != nil }, set: { if !$0 { validationMessage = nil } })) { Button("OK", role: .cancel) {} } message: { Text(validationMessage ?? "") }
        .alert("Extraction", isPresented: Binding(get: { retryMessage != nil }, set: { if !$0 { retryMessage = nil } })) { Button("OK", role: .cancel) {} } message: { Text(retryMessage ?? "") }
        .onChange(of: photoItems) { _, items in Task { await addImages(items) } }
    }

    private var sourceImages: some View {
        Section("Original cards") {
            if !images.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(Array(images.enumerated()), id: \.offset) { index, data in
                            if let image = UIImage(data: data) {
                                ZStack(alignment: .topTrailing) {
                                    Image(uiImage: image).resizable().scaledToFit().frame(height: 170).clipShape(RoundedRectangle(cornerRadius: 10))
                                    Button { images.remove(at: index) } label: { Image(systemName: "xmark.circle.fill").font(.title2).symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.65)) }.accessibilityLabel("Remove image \(index + 1)")
                                }
                            }
                        }
                    }
                }
            }
            PhotosPicker(selection: $photoItems, maxSelectionCount: 8, matching: .images) { Label(images.isEmpty ? "Add recipe images" : "Add more images", systemImage: "photo.badge.plus") }
            Text("Keep the original nearby while checking highlighted fields.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func addImages(_ items: [PhotosPickerItem]) async {
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data), let compressed = image.jpegData(compressionQuality: 0.88) { images.append(compressed) }
        }
        photoItems = []
    }

    @ViewBuilder private var aiReviewSections: some View {
        if let interpretations = draft.interpretations, !interpretations.isEmpty {
            Section {
                ForEach(interpretations) { item in AIInterpretationRow(item: item) }
            } header: { Label("AI interpretations to review", systemImage: "sparkles") }
              footer: { Text("These notes explain where the model used context to read unclear text. Check the original card before saving low-confidence fields.") }
        }
        if let substitutions = draft.substitutions, !substitutions.isEmpty {
            Section {
                ForEach(substitutions) { item in AISubstitutionEditorRow(item: item) }
            } header: { Text("AI substitution ideas") }
              footer: { Text("Suggestions are optional. They do not change the saved ingredient list automatically.") }
        }
    }

    private func timeField(_ title: String, value: Binding<Int?>) -> some View {
        HStack { Text(title); Spacer(); TextField("Unknown", value: value, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 100) }
    }

    private var ingredientsEditor: some View {
        Section("Ingredients") {
            ForEach(Array(draft.ingredients.indices), id: \.self) { index in
                IngredientEditorRow(ingredient: $draft.ingredients[index])
                    .contextMenu {
                        Button("Split at comma") { splitIngredient(at: index) }
                        Button("Merge with next") { mergeIngredient(at: index) }.disabled(index >= draft.ingredients.count - 1)
                    }
            }
            .onDelete { draft.ingredients.remove(atOffsets: $0) }
            .onMove { draft.ingredients.move(fromOffsets: $0, toOffset: $1) }
            Button { draft.ingredients.append(RecipeIngredient()) } label: { Label("Add ingredient", systemImage: "plus") }
        }
    }

    private var stepsEditor: some View {
        Section("Steps") {
            ForEach(Array(draft.steps.indices), id: \.self) { index in
                StepEditorRow(number: index + 1, step: $draft.steps[index])
                    .contextMenu {
                        Button("Split at first sentence") { splitStep(at: index) }
                        Button("Merge with next") { mergeStep(at: index) }.disabled(index >= draft.steps.count - 1)
                    }
            }
            .onDelete { draft.steps.remove(atOffsets: $0) }
            .onMove { draft.steps.move(fromOffsets: $0, toOffset: $1) }
            Button { draft.steps.append(RecipeStep()) } label: { Label("Add step", systemImage: "plus") }
        }
    }

    private func save() {
        draft.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if draft.title.isEmpty { validationMessage = "Add a title, or save the recipe as a draft with a placeholder title."; return }
        if existing == nil, let match = DuplicateDetector.likelyDuplicate(for: draft, images: images, among: allRecipes) { duplicate = match; return }
        commit(replacing: existing)
    }

    private func commit(replacing record: RecipeRecord?) {
        if let record { record.payload = draft; record.images = images; record.isDraft = saveAsDraft }
        else { modelContext.insert(RecipeRecord(payload: draft, images: images, isDraft: saveAsDraft)) }
        try? modelContext.save(); onSave?(); dismiss()
    }

    @ViewBuilder private var nutritionEditor: some View {
        Section("Nutrition override per serving") {
            if draft.nutrition != nil {
                nutritionField("Calories", keyPath: \.calories, unit: "kcal")
                nutritionField("Total fat", keyPath: \.totalFat, unit: "g")
                nutritionField("Saturated fat", keyPath: \.saturatedFat, unit: "g")
                nutritionField("Carbohydrates", keyPath: \.carbohydrates, unit: "g")
                nutritionField("Fiber", keyPath: \.fiber, unit: "g")
                nutritionField("Sugars", keyPath: \.sugars, unit: "g")
                nutritionField("Protein", keyPath: \.protein, unit: "g")
                nutritionField("Sodium", keyPath: \.sodium, unit: "mg")
                Button("Remove nutrition estimate", role: .destructive) { draft.nutrition = nil }
            } else {
                Button("Add nutrition values") { draft.nutrition = NutritionEstimate(confidence: 1) }
                Text("Leave this unavailable when ingredient quantities are too incomplete for a responsible estimate.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func nutritionField(_ title: String, keyPath: WritableKeyPath<NutritionEstimate, Double>, unit: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: Binding(get: { draft.nutrition?[keyPath: keyPath] ?? 0 }, set: { value in var estimate = draft.nutrition ?? NutritionEstimate(); estimate[keyPath: keyPath] = value; draft.nutrition = estimate }), format: .number)
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
            Text(unit).foregroundStyle(.secondary)
        }
    }

    private func splitIngredient(at index: Int) {
        guard draft.ingredients.indices.contains(index), let comma = draft.ingredients[index].name.firstIndex(of: ",") else { return }
        var first = draft.ingredients[index]
        var second = first
        first.name = String(first.name[..<comma]).trimmingCharacters(in: .whitespaces)
        second.id = UUID(); second.name = String(second.name[second.name.index(after: comma)...]).trimmingCharacters(in: .whitespaces)
        second.quantity = nil; second.upperQuantity = nil; second.unit = ""
        draft.ingredients[index] = first; draft.ingredients.insert(second, at: index + 1)
    }

    private func mergeIngredient(at index: Int) {
        guard draft.ingredients.indices.contains(index + 1) else { return }
        draft.ingredients[index].name += " + " + draft.ingredients[index + 1].name
        draft.ingredients[index].originalText += " / " + draft.ingredients[index + 1].originalText
        draft.ingredients.remove(at: index + 1)
    }

    private func splitStep(at index: Int) {
        guard draft.steps.indices.contains(index), let period = draft.steps[index].text.firstIndex(of: "."), period < draft.steps[index].text.index(before: draft.steps[index].text.endIndex) else { return }
        var first = draft.steps[index]; var second = first
        first.text = String(first.text[...period]).trimmingCharacters(in: .whitespaces)
        second.id = UUID(); second.text = String(second.text[second.text.index(after: period)...]).trimmingCharacters(in: .whitespaces)
        second.durationSeconds = RecipeTextUtilities.duration(in: second.text)
        draft.steps[index] = first; draft.steps.insert(second, at: index + 1)
    }

    private func mergeStep(at index: Int) {
        guard draft.steps.indices.contains(index + 1) else { return }
        draft.steps[index].text += " " + draft.steps[index + 1].text
        draft.steps.remove(at: index + 1)
    }

    @MainActor private func retryExtraction() async {
        let uiImages = images.compactMap(UIImage.init(data:))
        guard !uiImages.isEmpty else { return }
        guard settings.hasAPIKey else {
            retryMessage = "Add your OpenAI API key in Settings first. Retry uses the multimodal AI model to read the original images directly."
            return
        }
        isRetrying = true; defer { isRetrying = false }
        do {
            let fresh = try await AIService.shared.extractRecipe(
                images: uiImages, key: settings.apiKey, endpoint: settings.customEndpoint, model: settings.aiModel
            )
            draft = mergeMissingFields(current: draft, fresh: fresh)
            retryMessage = "AI analysis finished. Existing values and corrections were preserved; empty fields and new AI insights were filled."
        } catch { retryMessage = error.localizedDescription }
    }

    private func mergeMissingFields(current: RecipePayload, fresh: RecipePayload) -> RecipePayload {
        var result = current
        if result.title.isEmpty || result.title == "Processing Scan" || result.title == "Untitled Recipe" { result.title = fresh.title }
        if result.summary.isEmpty { result.summary = fresh.summary }
        if result.source.isEmpty { result.source = fresh.source }
        if result.originalServings == nil { result.originalServings = fresh.originalServings }
        if result.prepMinutes == nil { result.prepMinutes = fresh.prepMinutes }
        if result.activeMinutes == nil { result.activeMinutes = fresh.activeMinutes }
        if result.cookMinutes == nil { result.cookMinutes = fresh.cookMinutes }
        if result.restingMinutes == nil { result.restingMinutes = fresh.restingMinutes }
        if result.totalMinutes == nil { result.totalMinutes = fresh.totalMinutes }
        if result.ingredients.isEmpty { result.ingredients = fresh.ingredients }
        if result.steps.isEmpty { result.steps = fresh.steps }
        if result.notes.isEmpty { result.notes = fresh.notes }
        if result.tags.isEmpty { result.tags = fresh.tags }
        if result.allergens.isEmpty { result.allergens = fresh.allergens }
        if result.dietaryAttributes.isEmpty { result.dietaryAttributes = fresh.dietaryAttributes }
        if result.meatTypes.isEmpty { result.meatTypes = fresh.meatTypes }
        if result.containsDairy == nil { result.containsDairy = fresh.containsDairy }
        if result.containsMeat == nil { result.containsMeat = fresh.containsMeat }
        if result.nutrition == nil { result.nutrition = fresh.nutrition }
        result.originalRecognizedText = fresh.originalRecognizedText
        result.inferredFields = Array(Set(result.inferredFields + fresh.inferredFields)).sorted()
        if result.interpretations?.isEmpty != false { result.interpretations = fresh.interpretations }
        if result.substitutions?.isEmpty != false { result.substitutions = fresh.substitutions }
        return result
    }

    private func stringArrayBinding(_ binding: Binding<[String]>) -> Binding<String> {
        Binding(get: { binding.wrappedValue.joined(separator: ", ") }, set: { binding.wrappedValue = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } })
    }

    private func optionalBoolBinding(_ binding: Binding<Bool?>) -> Binding<Int> {
        Binding(get: { binding.wrappedValue.map { $0 ? 1 : 0 } ?? -1 }, set: { binding.wrappedValue = $0 < 0 ? nil : $0 == 1 })
    }
}

private struct IngredientEditorRow: View {
    @Binding var ingredient: RecipeIngredient
    @State private var quantityText = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack { TextField("Quantity", text: Binding(get: { ingredient.quantity.map(KitchenQuantityFormatter.friendly) ?? "" }, set: { ingredient.quantity = QuantityParser.parse($0) })).frame(width: 70).keyboardType(.numbersAndPunctuation); TextField("Unit", text: $ingredient.unit).frame(width: 72); TextField("Ingredient", text: $ingredient.name) }
            HStack { TextField("Preparation or qualifier", text: $ingredient.preparation); Toggle("Optional", isOn: $ingredient.isOptional).labelsHidden(); ConfidenceBadge(confidence: ingredient.confidence, origin: ingredient.origin) }
            if !ingredient.originalText.isEmpty { Text("Original: \(ingredient.originalText)").font(.caption2).foregroundStyle(.secondary) }
        }
    }
}

private struct AIInterpretationRow: View {
    let item: AIInterpretation

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack { Text(item.field).font(.subheadline.bold()); Spacer(); ConfidenceBadge(confidence: item.confidence, origin: .inferred) }
            Text("“\(item.sourceText)” → \(item.interpretedAs)")
            if !item.explanation.isEmpty { Text(item.explanation).font(.caption).foregroundStyle(.secondary) }
            if !item.alternatives.isEmpty { Text("Also possible: \(item.alternatives.joined(separator: ", "))").font(.caption).foregroundStyle(TablekeepTheme.warning) }
        }.padding(.vertical, 4)
    }
}

private struct AISubstitutionEditorRow: View {
    let item: IngredientSubstitution

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(item.ingredientName) → \(item.replacement)").font(.subheadline.bold())
            if !item.ratio.isEmpty { Text("Ratio: \(item.ratio)").font(.caption) }
            if !item.changes.isEmpty { Text(item.changes).font(.caption).foregroundStyle(.secondary) }
            if !item.kosherImpact.isEmpty { Text("Kosher note: \(item.kosherImpact)").font(.caption).foregroundStyle(TablekeepTheme.paprika) }
            if !item.allergenWarning.isEmpty { Text("Allergen note: \(item.allergenWarning)").font(.caption).foregroundStyle(TablekeepTheme.warning) }
        }.padding(.vertical, 4)
    }
}

private struct StepEditorRow: View {
    let number: Int
    @Binding var step: RecipeStep
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) { Text("\(number)").font(.headline).foregroundStyle(TablekeepTheme.paprika); TextField("Instruction", text: $step.text, axis: .vertical).lineLimit(2...7); ConfidenceBadge(confidence: step.confidence, origin: step.origin) }
            HStack { TextField("Section", text: $step.section); TextField("Timer seconds", value: $step.durationSeconds, format: .number).keyboardType(.numberPad) }
            .font(.caption)
        }
    }
}
