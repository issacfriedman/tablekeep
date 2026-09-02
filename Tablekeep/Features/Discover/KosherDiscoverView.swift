import SwiftUI
import SwiftData

struct KosherDiscoverView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \RecipeRecord.updatedAt, order: .reverse) private var recipes: [RecipeRecord]
    @FocusState private var promptFocused: Bool

    @State private var query = ""
    @State private var recommendations: [AIRecipeRecommendation] = []
    @State private var kosherImports: [KosherImportedResult] = []
    @State private var isLoading = false
    @State private var searchPhase = "Understanding what you feel like eating"
    @State private var errorMessage: String?
    @State private var showSearchCostConfirmation = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                discoveryHero

                if isLoading {
                    AISearchThinkingView(phase: searchPhase)
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                } else if hasResults {
                    resultsContent
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else if let errorMessage {
                    ContentUnavailableView {
                        Label("AI search paused", systemImage: "sparkles")
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        Button("Try Again") { requestSearch() }
                    }
                    .frame(minHeight: 260)
                } else {
                    starterPrompts
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 34)
        }
        .navigationTitle("Ask Tablekeep")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.easeOut(duration: 0.3), value: isLoading)
        .animation(.easeOut(duration: 0.35), value: recommendations)
        .alert("Use OpenAI credits for this search?", isPresented: $showSearchCostConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Search & Import") { Task { await search() } }
                .accessibilityIdentifier("confirmAIRecipeSearchButton")
        } message: {
            Text("This uses your OpenAI API credits. The Kosher.com search will also read and structure matching recipe pages, then save complete recipes in Tablekeep. Nothing opens in Safari.")
        }
    }

    private var discoveryHero: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 15) {
                AIRecipeOrb(size: 66, activity: isLoading ? 0.9 : 0.3)
                VStack(alignment: .leading, spacing: 4) {
                    Text("What are you in the mood for?")
                        .font(.title2.bold())
                        .fontDesign(.serif)
                    Text("Describe the meal naturally. Include time, ingredients, dietary needs, or anything else that matters.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            ZStack(alignment: .topLeading) {
                if query.isEmpty {
                    Text("I want fish, nothing heavy, and it should take under 30 minutes. I have lemon and potatoes…")
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 14)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $query)
                    .focused($promptFocused)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 102, maxHeight: 150)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .accessibilityLabel("Ask Tablekeep what you want to cook")
                    .accessibilityIdentifier("aiRecipeSearchPrompt")
            }
            .background(.background.opacity(0.86), in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(TablekeepTheme.paprika.opacity(promptFocused ? 0.55 : 0.16), lineWidth: promptFocused ? 1.5 : 1))
            .shadow(color: TablekeepTheme.paprika.opacity(promptFocused ? 0.10 : 0), radius: 12)

            HStack {
                Label(indexLabel, systemImage: "internaldrive.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                Spacer()
                Button {
                    requestSearch()
                } label: {
                    HStack(spacing: 8) {
                        if isLoading { ProgressView().tint(.white) }
                        else { Image(systemName: "sparkles") }
                        Text(isLoading ? "Thinking…" : "Ask AI")
                    }
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .disabled(!canSearch)
                .accessibilityIdentifier("askAIRecipeSearchButton")
            }
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [TablekeepTheme.paper.opacity(0.92), TablekeepTheme.sage.opacity(0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 26)
        )
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(.white.opacity(0.75)))
    }

    private var starterPrompts: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Try asking")
                .font(.title3.bold())
                .fontDesign(.serif)
            ForEach(suggestions, id: \.self) { suggestion in
                Button {
                    query = suggestion
                    requestSearch()
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "sparkle.magnifyingglass")
                            .foregroundStyle(TablekeepTheme.paprika)
                        Text(suggestion)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(.primary)
                        Spacer(minLength: 0)
                        Image(systemName: "sparkles")
                            .font(.caption.bold())
                            .foregroundStyle(.tertiary)
                    }
                    .padding(14)
                    .background(TablekeepTheme.paper.opacity(0.58), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .disabled(!settings.hasAPIKey)
            }

            if !settings.hasAPIKey {
                Label("Add your OpenAI API key in Settings to use conversational search.", systemImage: "key.fill")
                    .font(.subheadline)
                    .foregroundStyle(TablekeepTheme.warning)
                    .padding(.top, 5)
            }
        }
    }

    @ViewBuilder
    private var resultsContent: some View {
        if !recommendations.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                resultHeading("From your recipe box", detail: "Semantically retrieved on this iPhone, then ranked by AI")
                ForEach(recommendations) { recommendation in
                    if let recipe = recipe(for: recommendation) {
                        NavigationLink {
                            RecipeDetailView(recipe: recipe)
                        } label: {
                            AIRecipeRecommendationCard(recipe: recipe, recommendation: recommendation)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }

        if !kosherImports.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                resultHeading("Imported from Kosher.com", detail: "Complete recipes are saved in Tablekeep and ready to cook")
                ForEach(kosherImports) { result in
                    NavigationLink {
                        RecipeDetailView(recipe: result.recipe)
                    } label: {
                        KosherImportRow(result: result)
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        Button("Ask something different", systemImage: "arrow.counterclockwise") {
            recommendations = []
            kosherImports = []
            errorMessage = nil
            promptFocused = true
        }
        .buttonStyle(.bordered)
    }

    private func resultHeading(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.title3.bold()).fontDesign(.serif)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var suggestions: [String] {
        [
            "I’m in the mood for fish, but I only have 30 minutes.",
            "What can I make with chicken, peppers, and pantry staples?",
            "Find a cozy pareve dinner that isn’t too heavy.",
            "I need an easy Shabbat dessert I can prepare ahead."
        ]
    }

    private var canSearch: Bool {
        settings.hasAPIKey && !isLoading && query.trimmingCharacters(in: .whitespacesAndNewlines).count >= 3
    }

    private var hasResults: Bool { !recommendations.isEmpty || !kosherImports.isEmpty }

    private var indexLabel: String {
        let ready = recipes.filter { !RecipeSemanticIndex.needsEmbedding($0, model: settings.embeddingModel) }.count
        return "Local AI index: \(ready) of \(recipes.count) recipes"
    }

    private func requestSearch() {
        guard canSearch else { return }
        promptFocused = false
        showSearchCostConfirmation = true
    }

    @MainActor
    private func search() async {
        let cleaned = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard settings.hasAPIKey, cleaned.count >= 3, !isLoading else { return }

        promptFocused = false
        isLoading = true
        recommendations = []
        kosherImports = []
        errorMessage = nil
        defer { isLoading = false }

        do {
            searchPhase = "Building your private recipe index"
            try await updateLocalIndex()

            searchPhase = "Finding recipes that fit your request"
            let queryVectors = try await AIService.shared.embeddings(
                for: [cleaned],
                key: settings.apiKey,
                responsesEndpoint: settings.customEndpoint,
                model: settings.embeddingModel
            )
            let queryVector = queryVectors.first ?? []
            let shortlist = RecipeSemanticIndex.rankedRecipes(queryEmbedding: queryVector, recipes: recipes)
            let candidates = shortlist.map(RecipeSemanticIndex.candidate)

            searchPhase = "Comparing your recipes and importing from Kosher.com"
            let localTask = Task {
                try await AIService.shared.recommendSavedRecipes(
                    query: cleaned,
                    candidates: candidates,
                    key: settings.apiKey,
                    endpoint: settings.customEndpoint,
                    model: settings.aiModel
                )
            }
            let webTask = Task {
                try await AIService.shared.importKosherRecipes(
                    query: cleaned,
                    key: settings.apiKey,
                    endpoint: settings.customEndpoint,
                    model: settings.aiModel
                )
            }

            var failures: [String] = []
            do { recommendations = try await localTask.value }
            catch { failures.append(error.localizedDescription) }
            do {
                let imports = try await webTask.value
                searchPhase = "Saving complete recipes in Tablekeep"
                kosherImports = try await saveKosherImports(imports)
            } catch {
                failures.append(error.localizedDescription)
            }

            if !hasResults {
                errorMessage = failures.first ?? "I couldn’t find a responsible match. Try describing the meal another way."
            }
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func updateLocalIndex() async throws {
        let stale = recipes.filter { RecipeSemanticIndex.needsEmbedding($0, model: settings.embeddingModel) }
        guard !stale.isEmpty else { return }

        for start in stride(from: 0, to: stale.count, by: 32) {
            let batch = Array(stale[start..<min(start + 32, stale.count)])
            let documents = batch.map(RecipeSemanticIndex.document)
            let vectors = try await AIService.shared.embeddings(
                for: documents,
                key: settings.apiKey,
                responsesEndpoint: settings.customEndpoint,
                model: settings.embeddingModel
            )
            for (recipe, pair) in zip(batch, zip(documents, vectors)) {
                recipe.searchEmbedding = pair.1
                recipe.searchEmbeddingFingerprint = RecipeSemanticIndex.fingerprint(for: pair.0)
                recipe.searchEmbeddingModel = settings.embeddingModel
            }
            try modelContext.save()
        }
    }

    private func recipe(for recommendation: AIRecipeRecommendation) -> RecipeRecord? {
        recipes.first { $0.id.uuidString == recommendation.recipeID }
    }

    @MainActor
    private func saveKosherImports(_ imports: [KosherRecipeImport]) async throws -> [KosherImportedResult] {
        var knownBySource: [String: RecipeRecord] = [:]
        for recipe in recipes {
            if let identity = Self.sourceIdentity(recipe.payload.source) {
                knownBySource[identity] = recipe
            }
        }

        var results: [KosherImportedResult] = []
        for candidate in imports where candidate.isImportable {
            guard let identity = Self.sourceIdentity(candidate.sourceURL) else { continue }
            if let existing = knownBySource[identity] {
                results.append(KosherImportedResult(recipe: existing, author: candidate.author, wasAlreadySaved: true))
                continue
            }

            var coverImage: Data?
            if let imageURL = candidate.trustedImageURL {
                coverImage = await AIService.shared.downloadKosherRecipeImage(from: imageURL)
            }
            let recipe = RecipeRecord(
                payload: candidate.preparedPayload,
                images: coverImage.map { [$0] } ?? []
            )
            modelContext.insert(recipe)
            knownBySource[identity] = recipe
            results.append(KosherImportedResult(recipe: recipe, author: candidate.author, wasAlreadySaved: false))
        }
        try modelContext.save()
        return results
    }

    private static func sourceIdentity(_ source: String) -> String? {
        guard let url = URL(string: source),
              let host = url.host?.lowercased(),
              host == "kosher.com" || host == "www.kosher.com" else { return nil }
        var path = url.path.lowercased()
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        return "kosher.com\(path)"
    }
}

private struct AIRecipeRecommendationCard: View {
    let recipe: RecipeRecord
    let recommendation: AIRecipeRecommendation

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            RecipeThumbnail(recipe: recipe)
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top) {
                    Text(recipe.title).font(.headline).fontDesign(.serif)
                    Spacer(minLength: 6)
                    if let minutes = recipe.totalMinutes {
                        Label("\(minutes)m", systemImage: "clock")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(recommendation.reason)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if !recommendation.matchedConstraints.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(recommendation.matchedConstraints, id: \.self) { constraint in
                                Text(constraint)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(TablekeepTheme.sage.opacity(0.12), in: Capsule())
                            }
                        }
                    }
                }
                if !recommendation.caveat.isEmpty {
                    Label(recommendation.caveat, systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(TablekeepTheme.warning)
                }
            }
        }
        .padding(13)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(TablekeepTheme.sage.opacity(0.12)))
    }
}

private struct RecipeThumbnail: View {
    let recipe: RecipeRecord

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 13)
                .fill(LinearGradient(colors: [TablekeepTheme.paper, TablekeepTheme.paprika.opacity(0.16)], startPoint: .topLeading, endPoint: .bottomTrailing))
            if let data = recipe.displayCoverImageData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: recipe.course.symbol).foregroundStyle(TablekeepTheme.sage)
            }
        }
        .frame(width: 76, height: 76)
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }
}

private struct AISearchThinkingView: View {
    let phase: String

    var body: some View {
        VStack(spacing: 16) {
            AIRecipeOrb(size: 112, activity: 1)
            Text(phase)
                .font(.headline)
                .contentTransition(.interpolate)
            Text("Tablekeep is reading the meaning of your request, not just matching words.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 38)
    }
}

struct AIRecipeOrb: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let size: CGFloat
    let activity: Float
    @State private var breathe = false

    var body: some View {
        ZStack {
            Circle()
                .fill(TablekeepTheme.paprika.opacity(0.17))
                .frame(width: size * 1.18, height: size * 1.18)
                .blur(radius: size * 0.12)
                .scaleEffect(breathe ? 1.06 : 0.94)
            Circle()
                .fill(
                    AngularGradient(
                        colors: [TablekeepTheme.paprika, TablekeepTheme.warning, TablekeepTheme.sage, TablekeepTheme.paprikaDark, TablekeepTheme.paprika],
                        center: .center
                    )
                )
                .frame(width: size, height: size)
                .rotationEffect(.degrees(breathe ? 14 : -8))
                .overlay {
                    Circle()
                        .fill(.white.opacity(0.22))
                        .scaleEffect(0.58 + CGFloat(activity) * 0.09)
                        .blur(radius: size * 0.06)
                }
                .shadow(color: TablekeepTheme.paprika.opacity(0.22), radius: size * 0.16)
        }
        .frame(width: size * 1.24, height: size * 1.24)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                breathe = true
            }
        }
    }
}

private struct KosherImportedResult: Identifiable {
    let recipe: RecipeRecord
    let author: String
    let wasAlreadySaved: Bool

    var id: UUID { recipe.id }
}

private struct KosherImportRow: View {
    let result: KosherImportedResult

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            RecipeThumbnail(recipe: result.recipe)
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top, spacing: 8) {
                    Text(result.recipe.title)
                        .font(.headline)
                        .fontDesign(.serif)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 4)
                    Label(result.wasAlreadySaved ? "Saved" : "Imported", systemImage: "checkmark.circle.fill")
                        .font(.caption2.bold())
                        .foregroundStyle(TablekeepTheme.sage)
                }
                if !result.author.isEmpty {
                    Text("Recipe by \(result.author)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if !result.recipe.payload.summary.isEmpty {
                    Text(result.recipe.payload.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                HStack(spacing: 10) {
                    Label("\(result.recipe.payload.ingredients.count) ingredients", systemImage: "list.bullet")
                    Label("\(result.recipe.payload.steps.count) steps", systemImage: "checklist")
                    if let minutes = result.recipe.totalMinutes {
                        Label("\(minutes)m", systemImage: "clock")
                    }
                }
                .font(.caption)
                .foregroundStyle(TablekeepTheme.sage)
                Text("Saved from Kosher.com")
                    .font(.caption2.bold())
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .background(TablekeepTheme.paper.opacity(0.52), in: RoundedRectangle(cornerRadius: 18))
        .contentShape(Rectangle())
    }
}
