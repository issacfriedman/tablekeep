import SwiftUI
import SwiftData

struct CollectionsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \RecipeCollection.createdAt) private var collections: [RecipeCollection]
    @Query private var recipes: [RecipeRecord]
    @State private var newName = ""
    @State private var showCreate = false

    var body: some View {
        Group {
            if collections.isEmpty { EmptyStateView(symbol: "archivebox", title: "No collections yet", message: "Group family favorites, holidays, or weeknight dinners.", actionTitle: "Create Collection") { showCreate = true } }
            else { List { ForEach(collections) { collection in NavigationLink { CollectionDetailView(collection: collection, recipes: recipes) } label: { Label { VStack(alignment: .leading) { Text(collection.name).font(.headline); Text("\(collection.recipeIDs.count) recipes").font(.caption).foregroundStyle(.secondary) } } icon: { Image(systemName: collection.symbol).foregroundStyle(TablekeepTheme.sage) } } }.onDelete(perform: delete) } }
        }
        .navigationTitle("Collections")
        .toolbar { Button { showCreate = true } label: { Image(systemName: "plus") }.accessibilityIdentifier("createCollectionButton") }
        .alert("New Collection", isPresented: $showCreate) { TextField("Name", text: $newName); Button("Create") { create() }.disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty); Button("Cancel", role: .cancel) {} }
    }
    private func create() { modelContext.insert(RecipeCollection(name: newName.trimmingCharacters(in: .whitespaces))); try? modelContext.save(); newName = "" }
    private func delete(_ offsets: IndexSet) { offsets.map { collections[$0] }.forEach(modelContext.delete); try? modelContext.save() }
}

struct CollectionDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var collection: RecipeCollection
    let recipes: [RecipeRecord]
    @State private var showPicker = false
    private var included: [RecipeRecord] { recipes.filter { collection.recipeIDs.contains($0.id) } }

    var body: some View {
        List {
            if included.isEmpty { Text("This collection is empty.").foregroundStyle(.secondary) }
            ForEach(included) { recipe in NavigationLink { RecipeDetailView(recipe: recipe) } label: { Label(recipe.title, systemImage: recipe.course.symbol) } }
                .onDelete { offsets in
                    let removedIDs = Set(offsets.map { included[$0].id })
                    collection.recipeIDs = collection.recipeIDs.filter { !removedIDs.contains($0) }
                    try? modelContext.save()
                }
        }
        .navigationTitle(collection.name)
        .toolbar { Button { showPicker = true } label: { Label("Add Recipes", systemImage: "plus") } }
        .sheet(isPresented: $showPicker) { NavigationStack { RecipeCollectionPicker(collection: collection, recipes: recipes) } }
    }
}

private struct RecipeCollectionPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var collection: RecipeCollection
    let recipes: [RecipeRecord]
    var body: some View {
        List(recipes) { recipe in
            Button { var ids = collection.recipeIDs; if ids.contains(recipe.id) { ids.removeAll { $0 == recipe.id } } else { ids.append(recipe.id) }; collection.recipeIDs = ids } label: {
                HStack { Text(recipe.title).foregroundStyle(.primary); Spacer(); if collection.recipeIDs.contains(recipe.id) { Image(systemName: "checkmark").foregroundStyle(TablekeepTheme.paprika) } }
            }
        }.navigationTitle("Choose Recipes").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { try? modelContext.save(); dismiss() } } }
    }
}
