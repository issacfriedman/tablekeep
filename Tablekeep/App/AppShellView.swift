import SwiftUI
import SwiftData

enum AppTab: Hashable {
    case recipes, discover, collections, cooking, settings
}

struct AppShellView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(TimerManager.self) private var timers
    @Query private var recipes: [RecipeRecord]
    @State private var selectedTab: AppTab = ProcessInfo.processInfo.arguments.contains("-discover-preview") ? .discover : .recipes
    @State private var showStartupMessage = false
    let startupMessage: String?

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack { RecipeLibraryView() }
                .tabItem { Label("Recipes", systemImage: "books.vertical.fill") }
                .tag(AppTab.recipes)
            NavigationStack { KosherDiscoverView() }
                .tabItem { Label("Discover", systemImage: "sparkles") }
                .tag(AppTab.discover)
            NavigationStack { CollectionsView() }
                .tabItem { Label("Collections", systemImage: "archivebox.fill") }
                .tag(AppTab.collections)
            NavigationStack { CookingDashboardView() }
                .tabItem { Label("Cooking", systemImage: "flame.fill") }
                .tag(AppTab.cooking)
            NavigationStack { SettingsView() }
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(AppTab.settings)
        }
        .overlay(alignment: .bottom) {
            if let timer = timers.ringingTimers.first {
                TimerAlarmBanner(timer: timer, additionalCount: max(0, timers.ringingTimers.count - 1))
                    .padding(.horizontal)
                    .padding(.bottom, 70)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: timers.isRinging)
        .onAppear {
            showStartupMessage = startupMessage != nil
            if ProcessInfo.processInfo.arguments.contains("-ui-testing") && recipes.isEmpty {
                SampleData.seedIfNeeded(context: modelContext)
            }
        }
        .alert("Storage Notice", isPresented: $showStartupMessage) {
            Button("OK", role: .cancel) {}
        } message: { Text(startupMessage ?? "") }
        .task {
            while !Task.isCancelled {
                timers.tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

private struct TimerAlarmBanner: View {
    @Environment(TimerManager.self) private var timers
    let timer: KitchenTimer
    let additionalCount: Int

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "alarm.waves.left.and.right.fill")
                .font(.title2)
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 2) {
                Text("Timer ringing").font(.caption.bold()).textCase(.uppercase)
                Text(timer.label).font(.headline).lineLimit(1)
                if additionalCount > 0 { Text("+\(additionalCount) more").font(.caption) }
            }
            Spacer()
            Button("Stop") { timers.stopAllRinging() }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(TablekeepTheme.paprikaDark)
        }
        .padding(14)
        .background(TablekeepTheme.paprika.gradient, in: RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.25), radius: 16, y: 6)
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Stop timer") { timers.stopAllRinging() }
    }
}
