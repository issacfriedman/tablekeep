import SwiftUI
import SwiftData
import PhotosUI

struct FridgeScanView: View {
    @Environment(AppSettings.self) private var settings
    @Query private var recipes: [RecipeRecord]
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var images: [UIImage] = []
    @State private var ingredients: [DetectedIngredient] = []
    @State private var showCamera = false
    @State private var showConsent = false
    @State private var isAnalyzing = false
    @State private var errorMessage: String?
    @State private var showMatches = false

    var body: some View {
        Form {
            Section {
                if images.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "refrigerator.fill").font(.system(size: 54)).foregroundStyle(TablekeepTheme.sage)
                        Text("Photograph what is visible. Tablekeep won’t guess freshness, expiration, container fullness, or exact quantities.").multilineTextAlignment(.center).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity).padding(.vertical, 24)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(Array(images.enumerated()), id: \.offset) { _, image in Image(uiImage: image).resizable().scaledToFill().frame(width: 120, height: 120).clipShape(RoundedRectangle(cornerRadius: 12)) } } }
                }
                PhotosPicker(selection: $photoItems, maxSelectionCount: 6, matching: .images) { Label(images.isEmpty ? "Choose Photos" : "Add More Photos", systemImage: "photo.on.rectangle.angled") }
                Button { showCamera = true } label: { Label("Take a Photo", systemImage: "camera") }
                if !images.isEmpty {
                    Button { if settings.hasAPIKey { showConsent = true } else { errorMessage = "Add an API key in Settings for photo recognition, or build the ingredient list manually below." } } label: { if isAnalyzing { ProgressView() } else { Label("Detect Visible Ingredients", systemImage: "sparkles") } }.disabled(isAnalyzing)
                }
            } header: { Text("Fridge or pantry photos") } footer: { Text("Photos are temporary unless you explicitly save the confirmed list.") }

            Section("Confirm ingredients") {
                if ingredients.isEmpty { Text("No ingredients added yet.").foregroundStyle(.secondary) }
                ForEach($ingredients) { $ingredient in
                    HStack {
                        Image(systemName: ingredient.isConfirmed ? "checkmark.circle.fill" : "questionmark.circle.fill").foregroundStyle(ingredient.isConfirmed ? TablekeepTheme.sage : TablekeepTheme.warning)
                        VStack(alignment: .leading) { TextField("Ingredient", text: $ingredient.name); TextField("Optional quantity", text: $ingredient.quantity).font(.caption) }
                        Toggle("Confirmed", isOn: $ingredient.isConfirmed).labelsHidden()
                    }
                }.onDelete { ingredients.remove(atOffsets: $0) }.onMove { ingredients.move(fromOffsets: $0, toOffset: $1) }
                Button { ingredients.append(DetectedIngredient(name: "", confidence: 1, isConfirmed: true)) } label: { Label("Add ingredient", systemImage: "plus") }
                Button("Use sample ingredients") { ingredients = ["eggs", "spinach", "bell pepper", "carrots", "lemon", "milk", "cheddar cheese"].map { DetectedIngredient(name: $0) } }.accessibilityIdentifier("sampleIngredientsButton")
            }
            Section {
                Button { showMatches = true } label: { Label("Find Recipes • \(ingredients.filter(\.isConfirmed).count) ingredients", systemImage: "magnifyingglass").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).disabled(ingredients.filter { $0.isConfirmed && !$0.name.isEmpty }.isEmpty || recipes.isEmpty).accessibilityIdentifier("findRecipesButton")
                Button("Save confirmed ingredient list") { saveList() }.disabled(ingredients.isEmpty)
            } footer: { if recipes.isEmpty { Text("Add recipes to your library before matching.") } }
        }
        .navigationTitle("Scan My Fridge")
        .onChange(of: photoItems) { _, items in Task { await load(items) } }
        .sheet(isPresented: $showCamera) { CameraImagePicker { if let image = $0 { images.append(image) } } }
        .alert("Send photos for analysis?", isPresented: $showConsent) {
            Button("Send to AI") { Task { await analyze() } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The selected household photos will be sent to the AI endpoint in Settings. Tablekeep removes no server-side copies; review your provider’s retention policy before continuing.") }
        .alert("Ingredient recognition", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) { Button("OK", role: .cancel) {} } message: { Text(errorMessage ?? "") }
        .navigationDestination(isPresented: $showMatches) { FridgeMatchesView(ingredients: ingredients, recipes: recipes) }
    }

    private func load(_ items: [PhotosPickerItem]) async {
        for item in items { if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { images.append(image) } }
        photoItems = []
    }

    @MainActor private func analyze() async {
        isAnalyzing = true; defer { isAnalyzing = false }
        do { ingredients = try await AIService.shared.detectIngredients(images: images, key: settings.apiKey, endpoint: settings.customEndpoint, model: settings.aiModel) }
        catch { errorMessage = error.localizedDescription }
    }

    private func saveList() {
        if let data = try? JSONEncoder().encode(ingredients.filter(\.isConfirmed)) { UserDefaults.standard.set(data, forKey: "fridge.savedIngredients") }
    }
}

struct FridgeMatchesView: View {
    let ingredients: [DetectedIngredient]
    let recipes: [RecipeRecord]
    @Environment(AppSettings.self) private var settings
    @State private var group: MatchGroup = .ready
    @State private var filters = SearchFilters()
    @State private var showFilters = false

    private var matches: [RecipeMatch] {
        let eligible = recipes.filter { RecipeSearchEngine.matches($0, query: "", filters: filters) }
        return IngredientMatcher.rank(recipes: eligible, available: ingredients, householdStaples: settings.householdStaples)
    }
    private var shown: [RecipeMatch] {
        switch group { case .ready: matches.filter(\.isReady); case .almost: matches.filter(\.isAlmostThere); case .all: matches }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Match group", selection: $group) { ForEach(MatchGroup.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                if shown.isEmpty { EmptyStateView(symbol: "carrot", title: "No recipes in this group", message: group == .ready ? "Try Almost There to see recipes missing one or two ingredients." : "Add or correct ingredients, then search again.").frame(minHeight: 380) }
                ForEach(shown) { match in NavigationLink { RecipeDetailView(recipe: match.recipe) } label: { MatchCard(match: match) }.buttonStyle(.plain) }
            }.padding()
        }
        .navigationTitle("What You Can Make").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button { showFilters = true } label: { Label(filters.count == 0 ? "Filter" : "Filter (\(filters.count))", systemImage: "line.3.horizontal.decrease.circle") } }
        .sheet(isPresented: $showFilters) { NavigationStack { FilterView(filters: $filters) } }
    }
}

private enum MatchGroup: String, CaseIterable, Identifiable { case ready = "Ready", almost = "Almost There", all = "All"; var id: String { rawValue } }

private struct MatchCard: View {
    let match: RecipeMatch
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) { VStack(alignment: .leading) { Text(match.recipe.title).font(.title3.bold()).fontDesign(.serif); Text(match.recipe.course.rawValue).font(.caption).foregroundStyle(.secondary) }; Spacer(); Text("\(match.percentage)%").font(.headline).foregroundStyle(match.isReady ? TablekeepTheme.sage : TablekeepTheme.paprika).padding(8).background(.thinMaterial, in: Capsule()) }
            if match.isReady { Label("All required ingredients are covered", systemImage: "checkmark.circle.fill").foregroundStyle(TablekeepTheme.sage) }
            else { Text("Missing: \(match.missingRequired.joined(separator: ", "))").foregroundStyle(TablekeepTheme.warning) }
            if !match.partial.isEmpty { Text("Partial matches: \(match.partial.joined(separator: ", "))").font(.caption).foregroundStyle(.secondary) }
            if !match.substitutions.isEmpty { Text(match.substitutions.joined(separator: " • ")).font(.caption).foregroundStyle(.secondary) }
            HStack { Label("\(match.available.count) available", systemImage: "checkmark"); Spacer(); if let total = match.recipe.totalMinutes { Label("\(total) min total", systemImage: "clock") } }.font(.caption)
        }.padding().background(TablekeepTheme.paper.opacity(0.62), in: RoundedRectangle(cornerRadius: 16))
    }
}
