import SwiftUI
import SwiftData
import UserNotifications

struct CookingDashboardView: View {
    @Environment(TimerManager.self) private var timerManager
    @Query private var recipes: [RecipeRecord]
    @State private var showNewTimer = false
    private var resumeRecipe: RecipeRecord? {
        guard let raw = UserDefaults.standard.string(forKey: "cooking.activeRecipeID"), let id = UUID(uuidString: raw) else { return nil }
        return recipes.first { $0.id == id }
    }

    var body: some View {
        @Bindable var timers = timerManager
        List {
            if let recipe = resumeRecipe {
                Section("Cooking session") { NavigationLink { CookingModeView(recipe: recipe) } label: { Label { VStack(alignment: .leading) { Text("Resume \(recipe.title)").font(.headline); Text("Continue where you left off").font(.caption).foregroundStyle(.secondary) } } icon: { Image(systemName: "flame.fill").foregroundStyle(TablekeepTheme.paprika) } } }
            }
            Section("Active timers") {
                if timers.timers.isEmpty { Text("No kitchen timers are running.").foregroundStyle(.secondary) }
                ForEach(timers.timers) { timer in TimerRow(timer: timer) }
            }
            if timers.notificationStatus == .denied && !timers.systemAlarmsAuthorized {
                Section { Label("Timer alerts are off. Timers still ring while Tablekeep is open, but they cannot alert you in the background. Enable Alarms or Notifications in iOS Settings.", systemImage: "bell.slash.fill").foregroundStyle(TablekeepTheme.warning) }
            }
        }
        .navigationTitle("Cooking")
        .toolbar { Button { showNewTimer = true } label: { Label("New Timer", systemImage: "plus") } }
        .sheet(isPresented: $showNewTimer) { NewTimerView() }
    }
}

struct TimerRow: View {
    @Environment(TimerManager.self) private var manager
    let timer: KitchenTimer
    @State private var renameValue = ""
    @State private var showRename = false
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(timer.label).font(.headline)
                Text(manager.ringingTimerIDs.contains(timer.id) ? "Ringing" : timer.remaining(at: manager.now).clockString)
                    .font(.title2.monospacedDigit().bold())
                    .foregroundStyle(timer.isFinished(at: manager.now) ? TablekeepTheme.paprika : .primary)
            }
            Spacer()
            if manager.ringingTimerIDs.contains(timer.id) {
                Button("Stop") { manager.cancel(timer.id) }.buttonStyle(.borderedProminent).tint(TablekeepTheme.paprika)
            }
            else if timer.isRunning && !timer.isFinished(at: manager.now) { Button { manager.pause(timer.id) } label: { Image(systemName: "pause.fill") }.buttonStyle(.bordered).accessibilityLabel("Pause \(timer.label)") }
            else if timer.pausedRemaining ?? 0 > 0 { Button { Task { await manager.resume(timer.id) } } label: { Image(systemName: "play.fill") }.buttonStyle(.bordered).accessibilityLabel("Resume \(timer.label)") }
            Button(role: .destructive) { manager.cancel(timer.id) } label: { Image(systemName: "xmark") }.buttonStyle(.borderless).accessibilityLabel("Cancel \(timer.label)")
        }
        .contextMenu { Button("Rename") { renameValue = timer.label; showRename = true } }
        .alert("Rename Timer", isPresented: $showRename) {
            TextField("Timer label", text: $renameValue)
            Button("Save") { Task { await manager.rename(timer.id, to: renameValue) } }
            Button("Cancel", role: .cancel) {}
        }
    }
}

struct NewTimerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(TimerManager.self) private var manager
    @State private var label = "Kitchen timer"
    @State private var minutes = 5
    var body: some View {
        NavigationStack {
            Form { TextField("Label", text: $label); Stepper("\(minutes) minutes", value: $minutes, in: 1...360) }
                .navigationTitle("New Timer").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Start") { Task { await manager.start(label: label, duration: TimeInterval(minutes * 60)); dismiss() } } } }
        }.presentationDetents([.medium])
    }
}
