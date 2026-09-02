import SwiftUI
import SwiftData

struct RecipeDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSettings.self) private var settings
    @Bindable var recipe: RecipeRecord
    @State private var checkedIngredients: Set<UUID> = []
    @State private var section = DetailSection.ingredients
    @State private var showEdit = false
    @State private var showDelete = false
    @State private var showExact: Set<UUID> = []
    @State private var showGenerateConfirmation = false
    @State private var isGeneratingImages = false
    @State private var generationProgress: String?
    @State private var aiMessage: String?

    init(recipe: RecipeRecord) { self.recipe = recipe }

    private var servingCount: Double { recipe.activeServingCount }

    private var servingBinding: Binding<Double> {
        Binding(
            get: { recipe.activeServingCount },
            set: {
                recipe.servingCountOverride = $0
                try? modelContext.save()
            }
        )
    }

    private var multiplier: Double {
        guard let original = recipe.payload.originalServings, original > 0 else { return 1 }
        return servingCount / original
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                hero
                VStack(alignment: .leading, spacing: 18) {
                    header
                    Picker("Recipe section", selection: $section) { ForEach(DetailSection.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                    if section == .ingredients { ingredients }
                    else { steps }
                    if let nutrition = recipe.payload.nutrition { nutritionView(nutrition) }
                    aiInsights
                    attributes
                    if !recipe.payload.notes.isEmpty { noteView }
                    originalCards
                }.padding(.horizontal)
            }.padding(.bottom, 32)
        }
        .ignoresSafeArea(edges: .top)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { recipe.isFavorite.toggle(); try? modelContext.save() } label: { Image(systemName: recipe.isFavorite ? "heart.fill" : "heart") }.accessibilityLabel(recipe.isFavorite ? "Remove favorite" : "Add favorite")
                Menu {
                    Button { showEdit = true } label: { Label("Edit", systemImage: "pencil") }
                    Button { requestImageGeneration() } label: {
                        Label(recipe.generatedCoverImageData == nil && recipe.generatedStepImages.isEmpty ? "Generate AI imagery" : "Regenerate AI imagery", systemImage: "sparkles")
                    }
                    .disabled(isGeneratingImages)
                    if recipe.generatedCoverImageData != nil || !recipe.generatedStepImages.isEmpty {
                        Button(role: .destructive) {
                            recipe.generatedCoverImageData = nil
                            recipe.removeGeneratedStepImages()
                            try? modelContext.save()
                        } label: { Label("Remove AI imagery", systemImage: "photo.badge.minus") }
                    }
                    ShareLink(item: shareText) { Label("Share ingredient list", systemImage: "square.and.arrow.up") }
                    Button(role: .destructive) { showDelete = true } label: { Label("Delete Recipe", systemImage: "trash") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $showEdit) { NavigationStack { RecipeEditorView(recipe: recipe) } }
        .alert("Delete this recipe?", isPresented: $showDelete) {
            Button("Delete", role: .destructive) { modelContext.delete(recipe); try? modelContext.save() }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The structured recipe and its original images will be removed from this device and, if enabled, iCloud.") }
        .confirmationDialog("Generate recipe and step images?", isPresented: $showGenerateConfirmation, titleVisibility: .visible) {
            Button("Generate \(recipe.payload.steps.count + 1) Images") { Task { await generateImages() } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("This creates one cover plus a unique cooking background for every step. OpenAI image generation may incur a charge. Existing generated images will be replaced; original recipe cards stay unchanged.") }
        .alert("AI Imagery", isPresented: Binding(get: { aiMessage != nil }, set: { if !$0 { aiMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(aiMessage ?? "") }
        .onAppear { recipe.lastViewedAt = Date(); try? modelContext.save() }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            Rectangle().fill(LinearGradient(colors: [TablekeepTheme.paprika.opacity(0.85), TablekeepTheme.paprikaDark], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(height: 280)
            if let data = recipe.displayCoverImageData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill().frame(height: 280).clipped().overlay(.black.opacity(0.18))
            } else {
                Image(systemName: recipe.course.symbol).font(.system(size: 90)).foregroundStyle(.white.opacity(0.28)).frame(maxWidth: .infinity, alignment: .trailing).padding(36)
            }
            Text(recipe.course.rawValue.uppercased()).font(.caption.bold()).tracking(1.4).foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 6).background(.black.opacity(0.35), in: Capsule()).padding()
            if isGeneratingImages {
                HStack(spacing: 9) { ProgressView().tint(.white); Text(generationProgress ?? "Creating images…").font(.caption.bold()) }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(.black.opacity(0.55), in: Capsule())
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 54).padding(.trailing)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(recipe.title).font(.largeTitle.bold()).fontDesign(.serif)
            if !recipe.payload.summary.isEmpty { Text(recipe.payload.summary).foregroundStyle(.secondary) }
            HStack(spacing: 16) {
                if let active = recipe.payload.activeMinutes { Label("\(active) min active", systemImage: "hand.raised.fill") }
                if let total = recipe.totalMinutes { Label("\(total) min total", systemImage: "clock.fill") }
            }.font(.subheadline).foregroundStyle(.secondary)
            NavigationLink { CookingModeView(recipe: recipe) } label: { Label("Start Cooking", systemImage: "flame.fill").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).controlSize(.large).accessibilityIdentifier("startCookingButton")
            NavigationLink { RecipeAssistantView(recipe: recipe) } label: {
                Label("Ask the Cooking Assistant", systemImage: "sparkles").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .accessibilityIdentifier("recipeAssistantButton")
        }
    }

    private var ingredients: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading) {
                    Text("Ingredients").font(.title2.bold()).fontDesign(.serif)
                    if recipe.payload.originalServings == nil { Text("Add an original serving count before scaling.").font(.caption).foregroundStyle(TablekeepTheme.warning) }
                }
                Spacer()
                Stepper(value: servingBinding, in: 1...50, step: 1) { Text("Serves \(KitchenQuantityFormatter.friendly(servingCount))").font(.subheadline.bold()) }.disabled(recipe.payload.originalServings == nil).fixedSize()
            }
            Text("Scaling changes quantities, not cooking time, temperature, vessel size, or batch count.").font(.caption).foregroundStyle(.secondary)
            ForEach(recipe.payload.ingredients) { ingredient in
                Button {
                    if checkedIngredients.contains(ingredient.id) { checkedIngredients.remove(ingredient.id) } else { checkedIngredients.insert(ingredient.id) }
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: checkedIngredients.contains(ingredient.id) ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(checkedIngredients.contains(ingredient.id) ? TablekeepTheme.sage : .secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(KitchenQuantityFormatter.display(ingredient, multiplier: multiplier, preference: settings.measurementSystem)).strikethrough(checkedIngredients.contains(ingredient.id)).foregroundStyle(.primary)
                            if showExact.contains(ingredient.id) { Text("Exact: \(KitchenQuantityFormatter.exact(ingredient, multiplier: multiplier)) • Original: \(ingredient.originalText)").font(.caption).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        ConfidenceBadge(confidence: ingredient.confidence, origin: ingredient.origin)
                    }.padding(.vertical, 4).contentShape(Rectangle())
                }.buttonStyle(.plain).contextMenu { Button(showExact.contains(ingredient.id) ? "Hide exact amount" : "Show exact amount") { if showExact.contains(ingredient.id) { showExact.remove(ingredient.id) } else { showExact.insert(ingredient.id) } } }
            }
            HStack {
                Button("Reset checklist") { checkedIngredients = [] }.font(.subheadline)
                Spacer()
                ShareLink(item: shareText) { Label("Share", systemImage: "square.and.arrow.up") }.font(.subheadline)
            }
        }
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Method").font(.title2.bold()).fontDesign(.serif)
            ForEach(Array(recipe.payload.steps.enumerated()), id: \.element.id) { index, step in
                let backgroundImage = recipe.generatedImage(for: step.id).flatMap(UIImage.init(data:))
                ZStack {
                    if let backgroundImage {
                        GeometryReader { geometry in
                            Image(uiImage: backgroundImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped()
                                .overlay(.black.opacity(0.58))
                        }
                    } else {
                        Rectangle().fill(.regularMaterial)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)").font(.headline).foregroundStyle(.white).frame(width: 32, height: 32).background(TablekeepTheme.paprika, in: Circle())
                        VStack(alignment: .leading, spacing: 6) {
                            Text(step.text)
                                .foregroundStyle(backgroundImage == nil ? Color.primary : Color.white)
                            if let duration = step.durationSeconds { Label(TimeInterval(duration).clockString, systemImage: "timer").font(.caption.bold()).foregroundStyle(backgroundImage == nil ? TablekeepTheme.paprika : Color.white) }
                        }
                        ConfidenceBadge(confidence: step.confidence, origin: step.origin)
                    }.padding()
                }
                .frame(maxWidth: .infinity)
                .frame(height: backgroundImage == nil ? nil : 168)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private func nutritionView(_ value: NutritionEstimate) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Estimated nutrition").font(.title2.bold()).fontDesign(.serif)
            if value.isAvailable {
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 7) {
                    nutritionRow("Calories", value.calories, "kcal"); nutritionRow("Total fat", value.totalFat, "g"); nutritionRow("Saturated fat", value.saturatedFat, "g"); nutritionRow("Carbohydrates", value.carbohydrates, "g"); nutritionRow("Fiber", value.fiber, "g"); nutritionRow("Sugars", value.sugars, "g"); nutritionRow("Protein", value.protein, "g"); nutritionRow("Sodium", value.sodium, "mg")
                }
            } else { Text("There is not enough information for a responsible estimate.").foregroundStyle(.secondary) }
            Text("Estimate only—not medical advice. Ingredient brands, preparation, substitutions, and serving sizes can materially change these values.").font(.caption).foregroundStyle(.secondary)
        }.padding().background(TablekeepTheme.paper.opacity(0.65), in: RoundedRectangle(cornerRadius: 16))
    }

    private func nutritionRow(_ title: String, _ value: Double, _ unit: String) -> some View {
        GridRow { Text(title); Spacer(); Text("\(Int(value.rounded())) \(unit)").bold() }
    }

    private var attributes: some View {
        VStack(alignment: .leading, spacing: 9) {
            if !recipe.payload.dietaryAttributes.isEmpty { Text("Dietary notes").font(.headline); FlowTags(values: recipe.payload.dietaryAttributes, color: TablekeepTheme.sage) }
            if !recipe.payload.allergens.isEmpty { Text("Likely allergens").font(.headline); FlowTags(values: recipe.payload.allergens, color: TablekeepTheme.warning) }
            if !recipe.payload.allergens.isEmpty { Text("AI allergen detection is an aid, never a safety guarantee. Check labels, substitutions, preparation, and cross-contamination yourself.").font(.caption).foregroundStyle(.secondary) }
        }
    }

    @ViewBuilder private var aiInsights: some View {
        let substitutions = recipe.payload.substitutions ?? []
        let interpretations = recipe.payload.interpretations ?? []
        if !substitutions.isEmpty || !interpretations.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Label("AI kitchen notes", systemImage: "sparkles").font(.title2.bold()).fontDesign(.serif)
                if !interpretations.isEmpty {
                    Text("How unclear text was interpreted").font(.headline)
                    ForEach(interpretations) { item in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack { Text(item.field).font(.subheadline.bold()); Spacer(); ConfidenceBadge(confidence: item.confidence, origin: .inferred) }
                            Text("“\(item.sourceText)” → \(item.interpretedAs)")
                            if !item.explanation.isEmpty { Text(item.explanation).font(.caption).foregroundStyle(.secondary) }
                            if !item.alternatives.isEmpty { Text("Other possibilities: \(item.alternatives.joined(separator: ", "))").font(.caption).foregroundStyle(TablekeepTheme.warning) }
                        }.padding().background(TablekeepTheme.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    }
                }
                if !substitutions.isEmpty {
                    Text("Ingredient substitutions").font(.headline)
                    ForEach(substitutions) { item in SubstitutionCard(item: item) }
                    Text("Suggestions can change taste, texture, allergens, and kosher status. Check labels and your own dietary requirements before using them.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var noteView: some View { VStack(alignment: .leading) { Text("Notes").font(.title2.bold()).fontDesign(.serif); Text(recipe.payload.notes).padding().frame(maxWidth: .infinity, alignment: .leading).background(TablekeepTheme.paper.opacity(0.55), in: RoundedRectangle(cornerRadius: 14)) } }

    @ViewBuilder private var originalCards: some View {
        if !recipe.images.isEmpty {
            VStack(alignment: .leading) {
                Text("Original cards").font(.title2.bold()).fontDesign(.serif)
                ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(Array(recipe.images.enumerated()), id: \.offset) { _, data in if let image = UIImage(data: data) { Image(uiImage: image).resizable().scaledToFit().frame(height: 220).clipShape(RoundedRectangle(cornerRadius: 12)) } } } }
            }
        }
    }

    private var shareText: String {
        let lines = recipe.payload.ingredients.map { "• \(KitchenQuantityFormatter.display($0, multiplier: multiplier, preference: settings.measurementSystem))" }
        return ([recipe.title, "Serves \(KitchenQuantityFormatter.friendly(servingCount))", ""] + lines).joined(separator: "\n")
    }

    private func requestImageGeneration() {
        guard settings.hasAPIKey else {
            aiMessage = "Add your OpenAI API key in Settings before generating recipe imagery."
            return
        }
        showGenerateConfirmation = true
    }

    @MainActor private func generateImages() async {
        isGeneratingImages = true
        generationProgress = "Creating recipe cover…"
        defer {
            isGeneratingImages = false
            generationProgress = nil
        }
        var completedCount = 0
        do {
            recipe.generatedCoverImageData = try await AIService.shared.generateRecipeImage(
                for: recipe.payload, key: settings.apiKey, endpoint: settings.customEndpoint, model: settings.aiModel
            )
            try modelContext.save()

            var newlyGenerated: [String: Data] = [:]
            for (index, step) in recipe.payload.steps.enumerated() {
                guard !Task.isCancelled else { return }
                generationProgress = "Creating step \(index + 1) of \(recipe.payload.steps.count)…"
                let data = try await AIService.shared.generateStepImage(
                    for: recipe.payload,
                    step: step,
                    stepNumber: index + 1,
                    key: settings.apiKey,
                    endpoint: settings.customEndpoint,
                    model: settings.aiModel
                )
                recipe.setGeneratedImage(data, for: step.id)
                newlyGenerated[step.id.uuidString] = data
                completedCount += 1
                try modelContext.save()
            }
            recipe.generatedStepImages = newlyGenerated
            try modelContext.save()
            aiMessage = "Your cover and \(recipe.payload.steps.count) step backgrounds are ready for cooking mode. Original recipe-card images were kept separately."
        } catch {
            aiMessage = completedCount == 0
                ? error.localizedDescription
                : "Generated \(completedCount) step background\(completedCount == 1 ? "" : "s") before the request stopped: \(error.localizedDescription)"
        }
    }
}

private enum DetailSection: String, CaseIterable, Identifiable { case ingredients = "Ingredients", steps = "Steps"; var id: String { rawValue } }

struct FlowTags: View {
    let values: [String]
    let color: Color
    var body: some View { ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(values, id: \.self) { Text($0).font(.caption.bold()).padding(.horizontal, 9).padding(.vertical, 6).background(color.opacity(0.13), in: Capsule()).foregroundStyle(color) } } } }
}

private struct SubstitutionCard: View {
    let item: IngredientSubstitution

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.ingredientName).font(.subheadline.bold())
                Image(systemName: "arrow.right").font(.caption).foregroundStyle(.secondary)
                Text(item.replacement).font(.subheadline.bold()).foregroundStyle(TablekeepTheme.sage)
                Spacer()
                Text("\(Int((item.confidence * 100).rounded()))%").font(.caption2).foregroundStyle(.secondary)
            }
            if !item.ratio.isEmpty { Label(item.ratio, systemImage: "scalemass").font(.caption) }
            if !item.bestFor.isEmpty { Text(item.bestFor).font(.caption).foregroundStyle(.secondary) }
            if !item.changes.isEmpty { Text("Changes: \(item.changes)").font(.caption).foregroundStyle(.secondary) }
            if !item.kosherImpact.isEmpty { Label(item.kosherImpact, systemImage: "checkmark.seal").font(.caption).foregroundStyle(TablekeepTheme.paprika) }
            if !item.allergenWarning.isEmpty { Label(item.allergenWarning, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(TablekeepTheme.warning) }
        }.padding().background(TablekeepTheme.paper.opacity(0.65), in: RoundedRectangle(cornerRadius: 14))
    }
}
