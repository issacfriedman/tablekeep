import SwiftUI
import SwiftData

struct CookingModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(TimerManager.self) private var timerManager
    @Bindable var recipe: RecipeRecord
    @State private var index = 0
    @State private var showIngredients = false
    @State private var showAssistant = false
    @State private var customTimer: RecipeStep?

    private var steps: [RecipeStep] { recipe.payload.steps }
    private var current: RecipeStep? { steps.indices.contains(index) ? steps[index] : nil }
    private var currentStepTimers: [KitchenTimer] {
        guard let current else { return [] }
        return timerManager.timers.filter { timerMatches($0, step: current) }
    }
    private var currentStepTimer: KitchenTimer? { currentStepTimers.first }
    private var otherTimers: [KitchenTimer] {
        let currentIDs = Set(currentStepTimers.map(\.id))
        return timerManager.timers.filter { !currentIDs.contains($0.id) }
    }

    var body: some View {
        ZStack {
            GeometryReader { geometry in
                cookingBackground(size: geometry.size)
            }
            .ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                if let step = current { stepContent(step) }
                else { EmptyStateView(symbol: "text.badge.xmark", title: "No cooking steps", message: "Edit this recipe to add instructions.") }
                controls
            }.foregroundStyle(.white)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showIngredients) { NavigationStack { CookingIngredientsView(recipe: recipe) } }
        .sheet(isPresented: $showAssistant) { NavigationStack { RecipeAssistantView(recipe: recipe, focusedStepIndex: index) } }
        .sheet(item: $customTimer) { step in SuggestedTimerView(step: step, recipeID: recipe.id) }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true; UserDefaults.standard.set(recipe.id.uuidString, forKey: "cooking.activeRecipeID") }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .animation(.easeInOut(duration: 0.45), value: index)
    }

    @ViewBuilder private func cookingBackground(size: CGSize) -> some View {
        if let step = current,
           let data = recipe.generatedImage(for: step.id),
           let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size.width, height: size.height)
                .clipped()
                .id(step.id)
                .transition(.opacity)
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.72), location: 0),
                            .init(color: .black.opacity(0.42), location: 0.38),
                            .init(color: .black.opacity(0.76), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
        } else if let data = recipe.displayCoverImageData, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size.width, height: size.height)
                .clipped()
                .overlay { Color.black.opacity(0.68) }
        } else {
            LinearGradient(colors: [.black, Color(red: 0.09, green: 0.09, blue: 0.08)], startPoint: .top, endPoint: .bottom)
                .frame(width: size.width, height: size.height)
        }
    }

    private var topBar: some View {
        VStack(spacing: 12) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44).background(.white.opacity(0.1), in: Circle()) }.accessibilityLabel("Close cooking mode")
                Spacer()
                if !timerManager.timers.isEmpty { Label("\(timerManager.timers.count) timer\(timerManager.timers.count == 1 ? "" : "s")", systemImage: "timer").font(.subheadline.bold()).foregroundStyle(Color.green).padding(.horizontal, 12).padding(.vertical, 8).background(.white.opacity(0.1), in: Capsule()) }
                Button { showAssistant = true } label: {
                    Image(systemName: "sparkles").frame(width: 44, height: 44).background(.white.opacity(0.1), in: Circle())
                }
                .accessibilityLabel("Ask the cooking assistant")
            }
            ProgressView(value: steps.isEmpty ? 0 : Double(index + 1), total: Double(max(1, steps.count))).tint(TablekeepTheme.paprika)
        }.padding()
    }

    private func stepContent(_ step: RecipeStep) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("STEP \(index + 1) OF \(steps.count)").font(.caption.bold()).tracking(1.2).foregroundStyle(Color.green)
                    Spacer()
                    Button {
                        recipe.setStep(step.id, completed: !recipe.isStepCompleted(step.id))
                        try? modelContext.save()
                    } label: {
                        Label(recipe.isStepCompleted(step.id) ? "Done" : "Mark done",
                              systemImage: recipe.isStepCompleted(step.id) ? "checkmark.circle.fill" : "circle")
                            .font(.caption.bold())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(recipe.isStepCompleted(step.id) ? Color.green : Color.white.opacity(0.8))
                }
                Text(step.text).font(.system(.largeTitle, design: .serif, weight: .bold)).minimumScaleFactor(0.7)
                if !step.linkedIngredientNames.isEmpty { FlowTags(values: step.linkedIngredientNames, color: .green) }
                if let duration = step.durationSeconds {
                    if let timer = currentStepTimer {
                        activeStepTimer(timer)
                    } else {
                        VStack(alignment: .leading, spacing: 14) {
                            Label("Suggested timer", systemImage: "timer").foregroundStyle(TablekeepTheme.paprika).font(.headline)
                            Text(TimeInterval(duration).clockString).font(.system(size: 54, weight: .bold, design: .rounded)).monospacedDigit()
                            Button("Start timer") { customTimer = step }.buttonStyle(.borderedProminent).controlSize(.large).frame(maxWidth: .infinity)
                        }.padding(20).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
                    }
                }
                if !otherTimers.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(timerManager.isRinging ? "Timer ready" : "Running now").font(.headline)
                        ForEach(otherTimers) { timer in
                            HStack {
                                Text(timer.label).lineLimit(1)
                                Spacer()
                                if timerManager.ringingTimerIDs.contains(timer.id) {
                                    Button("Stop") { timerManager.cancel(timer.id) }
                                        .buttonStyle(.borderedProminent).tint(TablekeepTheme.paprika)
                                } else {
                                    Text(timer.remaining(at: timerManager.now).clockString).monospacedDigit()
                                }
                            }.padding(.vertical, 5)
                        }
                    }
                    .padding(16)
                    .background(.black.opacity(0.38), in: RoundedRectangle(cornerRadius: 16))
                }
            }.padding(24)
        }
    }

    private func activeStepTimer(_ timer: KitchenTimer) -> some View {
        let isFinished = timer.isFinished(at: timerManager.now) || timerManager.ringingTimerIDs.contains(timer.id)
        return VStack(alignment: .leading, spacing: 14) {
            Label(isFinished ? "Time’s up" : timer.pausedRemaining == nil ? "Step timer" : "Timer paused",
                  systemImage: isFinished ? "alarm.waves.left.and.right.fill" : "timer")
                .foregroundStyle(isFinished ? Color.white : TablekeepTheme.paprika)
                .font(.headline)
            Text(timer.remaining(at: timerManager.now).clockString)
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            HStack(spacing: 12) {
                if !isFinished {
                    if timer.pausedRemaining != nil {
                        Button { Task { await timerManager.resume(timer.id) } } label: { Label("Resume", systemImage: "play.fill") }
                    } else {
                        Button { timerManager.pause(timer.id) } label: { Label("Pause", systemImage: "pause.fill") }
                    }
                }
                Button(role: .destructive) { timerManager.cancel(timer.id) } label: {
                    Label(isFinished ? "Stop" : "Cancel", systemImage: "stop.fill")
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(20)
        .background(isFinished ? TablekeepTheme.paprika.opacity(0.82) : .white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
    }

    private func timerMatches(_ timer: KitchenTimer, step: RecipeStep) -> Bool {
        if timer.stepID == step.id { return true }
        guard timer.stepID == nil, timer.recipeID == recipe.id else { return false }
        return timer.label == String(step.text.prefix(36))
    }

    private var controls: some View {
        HStack(spacing: 18) {
            Button { index = max(0, index - 1) } label: { Label("Previous", systemImage: "chevron.left").labelStyle(.iconOnly).frame(width: 58, height: 58).background(.white.opacity(0.1), in: Circle()) }.disabled(index == 0)
            Button { showIngredients = true } label: { Label("Ingredients", systemImage: "list.bullet").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
            Button { advance() } label: { Label(index == steps.count - 1 ? "Finish" : "Next", systemImage: index == steps.count - 1 ? "checkmark" : "chevron.right").labelStyle(.iconOnly).frame(width: 58, height: 58).background(TablekeepTheme.paprika, in: Circle()) }
        }.padding().background(.black.opacity(0.35))
    }

    private func advance() {
        if let current { recipe.setStep(current.id, completed: true) }
        try? modelContext.save()
        if index < steps.count - 1 { index += 1 }
        else { recipe.lastCookedAt = Date(); try? modelContext.save(); UserDefaults.standard.removeObject(forKey: "cooking.activeRecipeID"); dismiss() }
    }
}

private struct SuggestedTimerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(TimerManager.self) private var manager
    let step: RecipeStep
    let recipeID: UUID
    @State private var label: String
    @State private var minutes: Int
    init(step: RecipeStep, recipeID: UUID) { self.step = step; self.recipeID = recipeID; _label = State(initialValue: String(step.text.prefix(36))); _minutes = State(initialValue: max(1, (step.durationSeconds ?? 60) / 60)) }
    var body: some View {
        NavigationStack { Form { TextField("Timer label", text: $label); Stepper("\(minutes) minutes", value: $minutes, in: 1...360) }.navigationTitle("Start Timer").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Start") { Task { await manager.start(label: label, duration: TimeInterval(minutes * 60), recipeID: recipeID, stepID: step.id); dismiss() } } } } }.presentationDetents([.medium])
    }
}

private struct CookingIngredientsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    let recipe: RecipeRecord
    @State private var checked: Set<UUID> = []
    private var multiplier: Double {
        guard let original = recipe.payload.originalServings, original > 0 else { return 1 }
        return recipe.activeServingCount / original
    }
    var body: some View {
        List(recipe.payload.ingredients) { ingredient in Button { if checked.contains(ingredient.id) { checked.remove(ingredient.id) } else { checked.insert(ingredient.id) } } label: { HStack { Image(systemName: checked.contains(ingredient.id) ? "checkmark.circle.fill" : "circle"); Text(KitchenQuantityFormatter.display(ingredient, multiplier: multiplier, preference: settings.measurementSystem)).foregroundStyle(.primary) } } }.navigationTitle("Ingredients · serves \(KitchenQuantityFormatter.friendly(recipe.activeServingCount))").toolbar { Button("Done") { dismiss() } }
    }
}
