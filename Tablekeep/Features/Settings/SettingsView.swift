import SwiftUI
import SwiftData
import UserNotifications

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(TimerManager.self) private var timers
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Query private var recipes: [RecipeRecord]
    @Query private var collections: [RecipeCollection]
    @State private var apiKey = ""
    @State private var showKey = false
    @State private var keyMessage: String?
    @State private var newStaple = ""
    @State private var showDelete = false
    @State private var showRestart = false

    var body: some View {
        @Bindable var prefs = settings
        Form {
            Section {
                HStack { Group { if showKey { TextField("OpenAI API key", text: $apiKey) } else { SecureField("OpenAI API key", text: $apiKey) } }.textInputAutocapitalization(.never).autocorrectionDisabled(); Button { showKey.toggle() } label: { Image(systemName: showKey ? "eye.slash" : "eye") }.accessibilityLabel(showKey ? "Hide API key" : "Show API key") }
                TextField("Model", text: $prefs.aiModel).textInputAutocapitalization(.never).autocorrectionDisabled()
                if prefs.aiModel != "gpt-5.6" { Button("Use recommended model (gpt-5.6)") { prefs.aiModel = "gpt-5.6" } }
                TextField("Live voice model", text: $prefs.realtimeModel).textInputAutocapitalization(.never).autocorrectionDisabled()
                if prefs.realtimeModel != "gpt-realtime-2.1" { Button("Use recommended live model (gpt-realtime-2.1)") { prefs.realtimeModel = "gpt-realtime-2.1" } }
                TextField("Recipe embedding model", text: $prefs.embeddingModel).textInputAutocapitalization(.never).autocorrectionDisabled()
                if prefs.embeddingModel != "text-embedding-3-small" { Button("Use recommended embedding model") { prefs.embeddingModel = "text-embedding-3-small" } }
                TextField("Responses API endpoint", text: $prefs.customEndpoint).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                Button("Save key securely") { do { try settings.saveAPIKey(apiKey); keyMessage = apiKey.isEmpty ? "The API key was removed." : "The API key is stored in this device’s Keychain." } catch { keyMessage = error.localizedDescription } }
                if settings.hasAPIKey { Label("API key configured", systemImage: "checkmark.shield.fill").foregroundStyle(TablekeepTheme.sage) }
            } header: { Text("AI intelligence") } footer: { Text("Long-running Responses jobs continue at OpenAI when Tablekeep is in the background, and Tablekeep keeps their response IDs so an interrupted screen can resume instead of paying to start the same work again. These background responses are stored under your OpenAI project’s retention policy. The main model handles direct multimodal recipe extraction, nutrition estimates, ambiguity analysis, substitutions, full Kosher.com recipe search and import, typed cooking help, and GPT Image covers and cooking-step backgrounds. GPT Realtime provides two-way live voice only while its live session is connected. When Tablekeep builds or refreshes its local semantic index, recipe text is sent to the configured embeddings endpoint and the returned vectors are stored on this device. A production release should issue short-lived realtime credentials from an authenticated, rate-limited backend instead of exposing provider access from the app.") }

            Section("Measurements") { Picker("Preferred system", selection: $prefs.measurementSystem) { ForEach(MeasurementSystemPreference.allCases) { Text($0.rawValue).tag($0) } } }

            Section {
                Toggle("Private iCloud sync", isOn: Binding(
                    get: { iCloudCapabilityAvailable && prefs.iCloudSyncEnabled },
                    set: { prefs.iCloudSyncEnabled = $0; showRestart = true }
                ))
                    .disabled(!iCloudCapabilityAvailable)
                Label(
                    iCloudCapabilityAvailable && prefs.iCloudSyncEnabled ? "Requested for next launch" : "Local storage only",
                    systemImage: iCloudCapabilityAvailable && prefs.iCloudSyncEnabled ? "icloud.fill" : "iphone"
                )
            } header: { Text("iCloud") } footer: {
                if iCloudCapabilityAvailable {
                    Text("Sync requires an iCloud account and the app’s private CloudKit container. Relaunch Tablekeep after changing this setting. Conflicts are retained by SwiftData/CloudKit rather than silently replacing a local file.")
                } else {
                    Text("iCloud sync is unavailable in development builds signed by a Personal Team. The app will keep your library locally on this device.")
                }
            }

            Section {
                ForEach(prefs.householdStaples, id: \.self) { staple in Text(staple) }.onDelete { prefs.householdStaples.remove(atOffsets: $0) }
                HStack { TextField("Add staple", text: $newStaple); Button("Add") { let value = newStaple.trimmingCharacters(in: .whitespaces); if !value.isEmpty { prefs.householdStaples.append(value); newStaple = "" } } }
            } header: { Text("Household staples") } footer: { Text("Staples count as available during fridge matching. They never count as recognized from a photo.") }

            Section("Timers") {
                HStack { Text("Notification status"); Spacer(); Text(notificationLabel).foregroundStyle(.secondary) }
                if timers.notificationStatus == .denied { Button("Open iOS Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } } }
            }

            Section("Privacy and data") {
                Text("Recipes and images stay on-device unless you enable iCloud or explicitly submit selected content for AI analysis. Tablekeep does not require an account.")
                Button("Delete all recipes and collections", role: .destructive) { showDelete = true }
            }

            Section("Demo") { Button("Replace library with sample recipes") { SampleData.seedIfNeeded(context: modelContext, force: true) }.accessibilityIdentifier("seedSampleRecipesSettings") }

            Section { LabeledContent("Version", value: "1.0"); LabeledContent("Minimum iOS", value: "17.0") }
        }
        .navigationTitle("Settings")
        .onAppear { apiKey = settings.apiKey; Task { await timers.refreshNotificationStatus() } }
        .alert("AI Settings", isPresented: Binding(get: { keyMessage != nil }, set: { if !$0 { keyMessage = nil } })) { Button("OK", role: .cancel) {} } message: { Text(keyMessage ?? "") }
        .alert("Relaunch required", isPresented: $showRestart) { Button("OK", role: .cancel) {} } message: { Text("Tablekeep chooses its local or iCloud store at launch. Close and reopen the app to apply this change.") }
        .alert("Delete your entire library?", isPresented: $showDelete) {
            Button("Delete Everything", role: .destructive) { recipes.forEach(modelContext.delete); collections.forEach(modelContext.delete); try? modelContext.save() }
            Button("Cancel", role: .cancel) {}
        } message: { Text("This removes local data and synced records when iCloud is enabled. This action cannot be undone.") }
    }

    private var notificationLabel: String {
        switch timers.notificationStatus { case .authorized, .provisional, .ephemeral: "On"; case .denied: "Off"; case .notDetermined: "Not requested"; @unknown default: "Unknown" }
    }

    private var iCloudCapabilityAvailable: Bool {
        #if TABLEKEEP_ICLOUD_AVAILABLE
        true
        #else
        false
        #endif
    }
}
