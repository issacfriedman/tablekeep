import SwiftUI

struct FilterView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var filters: SearchFilters
    @State private var includeText = ""
    @State private var excludeText = ""
    private let dietary = ["Vegetarian", "Vegan", "Gluten-free", "Dairy-free"]
    private let allergens = ["Dairy", "Gluten", "Eggs", "Peanuts", "Tree nuts", "Soy", "Fish", "Shellfish", "Sesame"]

    var body: some View {
        Form {
            Section("Time") {
                Picker("Total time", selection: $filters.maxTotalMinutes) {
                    Text("Any").tag(Int?.none)
                    ForEach([15, 30, 45, 60], id: \.self) { Text("Under \($0) min").tag(Int?.some($0)) }
                }
                Stepper("Custom active time: \(filters.maxActiveMinutes.map { "\($0) min" } ?? "Any")", value: Binding(get: { filters.maxActiveMinutes ?? 0 }, set: { filters.maxActiveMinutes = $0 == 0 ? nil : $0 }), in: 0...240, step: 5)
            }
            Section("Course") {
                Picker("Course", selection: $filters.course) {
                    Text("Any").tag(RecipeCourse?.none)
                    ForEach(RecipeCourse.allCases) { Text($0.rawValue).tag(RecipeCourse?.some($0)) }
                }
            }
            Section("Diet") {
                Picker("Dairy", selection: $filters.dairy) { ForEach(InclusionFilter.allCases) { Text($0.rawValue).tag($0) } }
                Picker("Meat", selection: $filters.meat) { ForEach(InclusionFilter.allCases) { Text($0.rawValue).tag($0) } }
                TextField("Meat type, such as chicken", text: $filters.meatType)
                tagGrid(dietary, selection: $filters.dietaryTags)
            }
            Section("Likely allergens") { tagGrid(allergens, selection: $filters.allergens) }
            Section("Ingredients") {
                tokenEntry("Must include", text: $includeText, values: $filters.includedIngredients)
                tokenEntry("Must exclude", text: $excludeText, values: $filters.excludedIngredients)
            }
            Section("History") {
                Toggle("Favorites only", isOn: $filters.favoritesOnly)
                Toggle("Recently cooked", isOn: $filters.recentlyCookedOnly)
            }
            Section { Button("Clear all", role: .destructive) { filters = SearchFilters() } }
        }
        .navigationTitle("Filters")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
    }

    @ViewBuilder private func tagGrid(_ values: [String], selection: Binding<Set<String>>) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(values, id: \.self) { value in
                    Button(value) {
                        if selection.wrappedValue.contains(value) { selection.wrappedValue.remove(value) } else { selection.wrappedValue.insert(value) }
                    }.buttonStyle(.bordered).tint(selection.wrappedValue.contains(value) ? TablekeepTheme.paprika : .secondary)
                }
            }
        }
    }

    @ViewBuilder private func tokenEntry(_ title: String, text: Binding<String>, values: Binding<[String]>) -> some View {
        VStack(alignment: .leading) {
            HStack { TextField(title, text: text); Button("Add") { let v = text.wrappedValue.trimmingCharacters(in: .whitespaces); if !v.isEmpty { values.wrappedValue.append(v); text.wrappedValue = "" } }.disabled(text.wrappedValue.isEmpty) }
            if !values.wrappedValue.isEmpty { Text(values.wrappedValue.joined(separator: " • ")).font(.caption).foregroundStyle(.secondary) }
        }
    }
}

struct AppliedFiltersView: View {
    @Binding var filters: SearchFilters
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                if let value = filters.maxTotalMinutes { chip("Under \(value) min") { filters.maxTotalMinutes = nil } }
                if let value = filters.maxActiveMinutes { chip("Active under \(value) min") { filters.maxActiveMinutes = nil } }
                if let course = filters.course { chip(course.rawValue) { filters.course = nil } }
                if filters.dairy != .any { chip("Dairy: \(filters.dairy.rawValue)") { filters.dairy = .any } }
                if filters.meat != .any { chip("Meat: \(filters.meat.rawValue)") { filters.meat = .any } }
                if !filters.meatType.isEmpty { chip(filters.meatType) { filters.meatType = "" } }
                ForEach(filters.dietaryTags.sorted(), id: \.self) { value in chip(value) { filters.dietaryTags.remove(value) } }
                ForEach(filters.allergens.sorted(), id: \.self) { value in chip("Allergen: \(value)") { filters.allergens.remove(value) } }
                ForEach(filters.includedIngredients, id: \.self) { value in chip("Has \(value)") { filters.includedIngredients.removeAll { $0 == value } } }
                ForEach(filters.excludedIngredients, id: \.self) { value in chip("No \(value)") { filters.excludedIngredients.removeAll { $0 == value } } }
                if filters.favoritesOnly { chip("Favorites") { filters.favoritesOnly = false } }
                if filters.recentlyCookedOnly { chip("Recently cooked") { filters.recentlyCookedOnly = false } }
                Button("Clear all") { filters = SearchFilters() }.font(.caption.bold())
            }
        }
    }
    private func chip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: "xmark").font(.caption) }.buttonStyle(.bordered).tint(TablekeepTheme.paprika)
    }
}
