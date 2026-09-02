import SwiftUI
import SwiftData

struct RecipeLibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \RecipeRecord.updatedAt, order: .reverse) private var recipes: [RecipeRecord]
    @Query private var collections: [RecipeCollection]
    @State private var query = ""
    @State private var filters = SearchFilters()
    @State private var sheet: LibrarySheet?

    private var filtered: [RecipeRecord] {
        recipes.filter { recipe in
            let collectionNames = collections.filter { $0.recipeIDs.contains(recipe.id) }.map(\.name)
            return RecipeSearchEngine.matches(recipe, query: query, filters: filters, collectionNames: collectionNames)
        }
    }

    var body: some View {
        Group {
            if recipes.isEmpty { emptyState }
            else { libraryContent }
        }
        .navigationTitle("Recipes")
        .searchable(text: $query, prompt: "Title, ingredient, source or tag")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { sheet = .filters } label: {
                    Label(filters.count == 0 ? "Filters" : "Filters, \(filters.count) applied", systemImage: filters.count == 0 ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
                }
            }
            ToolbarItem(placement: .topBarTrailing) { addMenu }
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .scan: CaptureRecipeView()
            case .manual: NavigationStack { RecipeEditorView(initialPayload: .empty, initialImages: []) }
            case .fridge: NavigationStack { FridgeScanView() }
            case .filters: NavigationStack { FilterView(filters: $filters) }
            }
        }
    }

    private var libraryContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                if !filters.isEmpty {
                    AppliedFiltersView(filters: $filters)
                }
                Button { sheet = .fridge } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "refrigerator.fill").font(.title2).foregroundStyle(TablekeepTheme.sage)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Cook with what you have").font(.headline)
                            Text("Scan ingredients and match your recipes").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(TablekeepTheme.paper, in: RoundedRectangle(cornerRadius: 18))
                }.buttonStyle(.plain).accessibilityIdentifier("scanFridgeButton")

                if filtered.isEmpty {
                    EmptyStateView(symbol: "magnifyingglass", title: "No matching recipes", message: "Try removing a filter or changing your search.", actionTitle: "Clear filters") { filters = SearchFilters(); query = "" }
                        .frame(minHeight: 320)
                } else {
                    recipeSection("Favorites", items: filtered.filter(\.isFavorite))
                    recipeSection("Drafts", items: filtered.filter(\.isDraft))
                    recipeSection("Recently viewed", items: filtered.filter { $0.lastViewedAt != nil }.sorted { ($0.lastViewedAt ?? .distantPast) > ($1.lastViewedAt ?? .distantPast) })
                    recipeSection("Recently cooked", items: filtered.filter { $0.lastCookedAt != nil }.sorted { ($0.lastCookedAt ?? .distantPast) > ($1.lastCookedAt ?? .distantPast) })
                    recipeSection(query.isEmpty && filters.isEmpty ? "Recently added" : "Results", items: filtered)
                }
            }.padding()
        }
    }

    private func recipeSection(_ title: String, items: [RecipeRecord]) -> some View {
        Group {
            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(title).font(.title2.bold()).fontDesign(.serif)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                        ForEach(items) { recipe in NavigationLink { RecipeDetailView(recipe: recipe) } label: { RecipeCardView(recipe: recipe) }.buttonStyle(.plain) }
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        EmptyStateView(symbol: "rectangle.stack.badge.plus", title: "Your recipe box is empty", message: "Scan a family recipe card, import photos, or type one in manually.", actionTitle: "Scan a recipe") { sheet = .scan }
            .overlay(alignment: .bottom) {
                Button("Try sample recipes") { SampleData.seedIfNeeded(context: modelContext, force: true) }
                    .padding(.bottom, 50).accessibilityIdentifier("sampleRecipesButton")
            }
    }

    private var addMenu: some View {
        Menu {
            Button { sheet = .scan } label: { Label("Scan Recipe", systemImage: "doc.viewfinder") }
            Button { sheet = .manual } label: { Label("Add Manually", systemImage: "square.and.pencil") }
            Button { sheet = .fridge } label: { Label("Scan My Fridge", systemImage: "refrigerator") }
        } label: { Image(systemName: "plus.circle.fill").font(.title3) }
        .accessibilityIdentifier("addRecipeMenu")
    }
}

private enum LibrarySheet: String, Identifiable { case scan, manual, fridge, filters; var id: String { rawValue } }

struct RecipeCardView: View {
    let recipe: RecipeRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(LinearGradient(colors: [TablekeepTheme.paper, TablekeepTheme.paprika.opacity(0.16)], startPoint: .topLeading, endPoint: .bottomTrailing))
                if let data = recipe.displayCoverImageData, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: recipe.course.symbol).font(.system(size: 36)).foregroundStyle(TablekeepTheme.sage)
                }
            }.frame(height: 120).clipped().clipShape(RoundedRectangle(cornerRadius: 14))
            Text(recipe.title).font(.headline).fontDesign(.serif).lineLimit(2)
            HStack(spacing: 5) {
                Image(systemName: "clock")
                Text(recipe.totalMinutes.map { "\($0) min" } ?? "Time unknown")
            }.font(.caption).foregroundStyle(.secondary)
            HStack {
                Text(recipe.course.rawValue).font(.caption2).padding(.horizontal, 7).padding(.vertical, 4).background(TablekeepTheme.sage.opacity(0.12), in: Capsule())
                Spacer()
                if recipe.isDraft { Text("Draft").font(.caption2.bold()).foregroundStyle(TablekeepTheme.warning) }
            }
        }.contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}
