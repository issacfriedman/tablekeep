import SwiftUI

struct GPTLiveRecipeView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(TimerManager.self) private var timerManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let recipe: RecipeRecord
    let focusedStepIndex: Int?
    let onMessage: (RecipeAssistantMessage) -> Void

    init(recipe: RecipeRecord, focusedStepIndex: Int? = nil, onMessage: @escaping (RecipeAssistantMessage) -> Void) {
        self.recipe = recipe
        self.focusedStepIndex = focusedStepIndex
        self.onMessage = onMessage
    }

    @State private var session = GPTLiveCookingSession()
    @State private var connectionError: String?
    @State private var appeared = false

    var body: some View {
        ZStack {
            liveBackground

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 20)
                voiceStage
                Spacer(minLength: 18)
                transcriptPanel
                Spacer(minLength: 18)
                controls
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(session.state.isActive)
        .task { await startSession() }
        .onDisappear { session.stop() }
    }

    private var liveBackground: some View {
        ZStack {
            Color(red: 0.09, green: 0.08, blue: 0.065).ignoresSafeArea()
            RadialGradient(
                colors: [TablekeepTheme.paprika.opacity(0.26), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 390
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [TablekeepTheme.sage.opacity(0.22), .clear],
                center: .bottomLeading,
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                endSession()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.headline)
                    .frame(width: 42, height: 42)
                    .background(.white.opacity(0.10), in: Circle())
            }
            .accessibilityLabel("Close GPT Live")

            VStack(alignment: .leading, spacing: 2) {
                Text("GPT Live")
                    .font(.headline)
                Text(recipe.title)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
            }
            Spacer()
            Label(session.outputRouteName, systemImage: "speaker.wave.2.fill")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.64))
                .lineLimit(1)
        }
        .foregroundStyle(.white)
    }

    private var voiceStage: some View {
        VStack(spacing: 22) {
            ZStack {
                ForEach(0..<3, id: \.self) { ring in
                    Circle()
                        .stroke(.white.opacity(0.08 - Double(ring) * 0.015), lineWidth: 1)
                        .frame(width: 218 + CGFloat(ring * 34), height: 218 + CGFloat(ring * 34))
                        .scaleEffect(reduceMotion ? 1 : 1 + CGFloat(activeLevel) * (0.08 + CGFloat(ring) * 0.025))
                        .animation(.easeOut(duration: 0.14), value: activeLevel)
                }
                AIRecipeOrb(size: 190, activity: activeLevel)
                    .scaleEffect(appeared ? 1 : 0.86)
                    .opacity(appeared ? 1 : 0)
            }
            .frame(height: 305)

            VStack(spacing: 7) {
                HStack(spacing: 8) {
                    if session.state == .connecting { ProgressView().tint(.white) }
                    Text(statusTitle).font(.title3.bold())
                }
                Text(statusDetail)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.62))
                    .multilineTextAlignment(.center)
            }
            .contentTransition(.interpolate)
        }
        .onAppear {
            guard !reduceMotion else { appeared = true; return }
            withAnimation(.easeOut(duration: 0.55)) { appeared = true }
        }
    }

    @ViewBuilder
    private var transcriptPanel: some View {
        if let displayedError {
            VStack(spacing: 12) {
                Label(displayedError, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                Button("Reconnect") { Task { await startSession() } }
                    .buttonStyle(.borderedProminent)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 20))
        } else if !session.liveAssistantTranscript.isEmpty || !session.liveUserTranscript.isEmpty {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if !session.liveUserTranscript.isEmpty {
                            caption(label: "You", text: session.liveUserTranscript, opacity: 0.56)
                        }
                        if !session.liveAssistantTranscript.isEmpty {
                            caption(label: "Tablekeep", text: session.liveAssistantTranscript, opacity: 1)
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("live-transcript-end")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 24)
                }
                .scrollIndicators(.hidden)
                .defaultScrollAnchor(.bottom)
                .onAppear { scrollTranscriptToEnd(proxy) }
                .onChange(of: session.liveUserTranscript) { _, _ in scrollTranscriptToEnd(proxy) }
                .onChange(of: session.liveAssistantTranscript) { _, _ in scrollTranscriptToEnd(proxy) }
            }
            .frame(height: 180)
            .padding(.horizontal, 8)
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.18),
                        .init(color: .black, location: 0.92),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .transition(.opacity)
        } else {
            VStack(spacing: 6) {
                Text(session.serverActivity)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.72))
                Text("This status comes from OpenAI, not only from your microphone.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.42))
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }

    private func caption(label: String, text: String, opacity: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.uppercased())
                .font(.caption2.bold())
                .foregroundStyle(.white.opacity(0.45))
            Text(AssistantMarkdownRenderer.render(text))
                .font(.body)
                .foregroundStyle(.white.opacity(opacity))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func scrollTranscriptToEnd(_ proxy: ScrollViewProxy) {
        DispatchQueue.main.async {
            proxy.scrollTo("live-transcript-end", anchor: .bottom)
        }
    }

    private var controls: some View {
        HStack(spacing: 38) {
            liveControl(
                title: session.isMuted ? "Unmute" : "Mute",
                symbol: session.isMuted ? "mic.slash.fill" : "mic.fill",
                color: .white.opacity(0.12)
            ) {
                session.toggleMute()
            }

            liveControl(title: "End", symbol: "xmark", color: TablekeepTheme.paprika) {
                endSession()
            }
        }
        .foregroundStyle(.white)
        .padding(.bottom, 10)
    }

    private func liveControl(title: String, symbol: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.title3.bold())
                    .frame(width: 62, height: 62)
                    .background(color, in: Circle())
                Text(title).font(.caption.bold())
            }
        }
        .buttonStyle(.plain)
    }

    private var activeLevel: Float {
        switch session.state {
        case .speaking: session.outputAudioLevel
        case .listening: session.inputAudioLevel
        case .thinking: 0.45
        case .idle, .connecting, .failed: 0.12
        }
    }

    private var statusTitle: String {
        switch session.state {
        case .idle: "Ready"
        case .connecting: "Connecting…"
        case .listening: session.isMuted ? "Microphone muted" : "Listening"
        case .thinking: "Thinking…"
        case .speaking: "Tablekeep is speaking"
        case .failed: "Connection stopped"
        }
    }

    private var statusDetail: String {
        switch session.state {
        case .idle: "Starting your recipe-aware assistant"
        case .connecting: "Opening a live audio session"
        case .listening: session.isMuted ? "Tap Unmute when you’re ready" : "Ask naturally — I already know this recipe"
        case .thinking: "Your turn reached GPT Live"
        case .speaking: "You can interrupt at any time"
        case .failed: "Review the message below and reconnect"
        }
    }

    @MainActor
    private func startSession() async {
        connectionError = nil
        do {
            try await session.start(
                recipe: recipe.payload,
                history: recipe.assistantMessages,
                activeServingCount: recipe.activeServingCount,
                completedStepNumbers: recipe.payload.steps.enumerated().compactMap {
                    recipe.isStepCompleted($0.element.id) ? $0.offset + 1 : nil
                },
                focusedStepNumber: focusedStepIndex.map { $0 + 1 },
                key: settings.apiKey,
                responsesEndpoint: settings.customEndpoint,
                model: settings.realtimeModel,
                onMessage: onMessage,
                onToolCall: { call in
                    await CookingAssistantToolExecutor(
                        recipe: recipe,
                        timerManager: timerManager,
                        modelContext: modelContext
                    ).execute(call)
                }
            )
        } catch {
            connectionError = error.localizedDescription
        }
    }

    private func endSession() {
        session.stop()
        dismiss()
    }

    private var displayedError: String? {
        if let connectionError { return connectionError }
        if case .failed(let message) = session.state { return message }
        return nil
    }
}
