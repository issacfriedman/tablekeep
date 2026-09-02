import SwiftUI
import SwiftData

struct RecipeAssistantView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppSettings.self) private var settings
    @Environment(TimerManager.self) private var timerManager
    @Bindable var recipe: RecipeRecord
    let focusedStepIndex: Int?

    @State private var messages: [RecipeAssistantMessage]
    @State private var question = ""
    @State private var isResponding = false
    @State private var errorMessage: String?
    @State private var showClearConfirmation = false
    @State private var showLiveSession = false
    @State private var answerTask: Task<Void, Never>?
    @FocusState private var questionFocused: Bool

    init(recipe: RecipeRecord, focusedStepIndex: Int? = nil) {
        self.recipe = recipe
        self.focusedStepIndex = focusedStepIndex
        _messages = State(initialValue: recipe.assistantMessages)
    }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                assistantHeader
                ScrollView {
                    LazyVStack(spacing: 14) {
                        if messages.isEmpty { welcome }
                        ForEach(messages) { message in
                            AssistantMessageBubble(message: message)
                                .id(message.id)
                        }
                        if isResponding, messages.last?.text.isEmpty == true {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("Thinking about this recipe…")
                            }
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id("thinking")
                        }
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
                .simultaneousGesture(TapGesture().onEnded { questionFocused = false })
                .onChange(of: messages.last?.text) { _, _ in scrollToBottom(proxy) }
                .onChange(of: messages.count) { _, _ in scrollToBottom(proxy) }

                composer
            }
        }
        .navigationTitle("Cooking Assistant")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Clear conversation", systemImage: "trash", role: .destructive) {
                        showClearConfirmation = true
                    }
                    .disabled(messages.isEmpty)
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .confirmationDialog("Clear this recipe’s assistant conversation?", isPresented: $showClearConfirmation) {
            Button("Clear Conversation", role: .destructive) { clearConversation() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The saved recipe itself will not be changed.")
        }
        .alert("Cooking Assistant", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
        .onDisappear {
            questionFocused = false
            answerTask?.cancel()
        }
        .fullScreenCover(isPresented: $showLiveSession) {
            GPTLiveRecipeView(recipe: recipe, focusedStepIndex: focusedStepIndex) { message in
                messages.append(message)
                persistMessages(excludingEmpty: true)
            }
        }
    }

    private var assistantHeader: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label("Live recipe help", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                Text(settings.hasAPIKey ? "READY" : "NEEDS KEY")
                    .font(.caption2.bold())
                    .foregroundStyle(settings.hasAPIKey ? TablekeepTheme.sage : TablekeepTheme.warning)
            }
            Text("Ask questions or control this recipe: timers, servings, and completed steps update in Tablekeep.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if !settings.hasAPIKey {
                Label("Add your OpenAI API key in Settings to ask or talk.", systemImage: "key")
                    .font(.caption.bold())
                    .foregroundStyle(TablekeepTheme.warning)
            }
        }
        .padding()
        .background(TablekeepTheme.paper.opacity(0.7))
        .contentShape(Rectangle())
        .onTapGesture { questionFocused = false }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                Text("Ask while you cook")
                    .font(.title2.bold())
                    .fontDesign(.serif)
                Text("Clarify an unclear card, understand a measurement, replace a missing ingredient, or ask what to do next.")
                    .foregroundStyle(.secondary)
            }

            ForEach(suggestedQuestions, id: \.self) { suggestion in
                Button {
                    submit(suggestion)
                } label: {
                    HStack(alignment: .top) {
                        Image(systemName: "bubble.left.and.text.bubble.right")
                        Text(suggestion).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(TablekeepTheme.paprika.opacity(0.08), in: RoundedRectangle(cornerRadius: 13))
                }
                .buttonStyle(.plain)
                .disabled(!settings.hasAPIKey || isResponding)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var composer: some View {
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 10) {
                TextField("Ask about this recipe", text: $question, axis: .vertical)
                    .focused($questionFocused)
                    .lineLimit(1...5)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 11)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 18))
                    .disabled(!settings.hasAPIKey || isResponding)
                    .accessibilityIdentifier("assistantQuestionField")
                    .onSubmit { submitQuestion() }

                Button {
                    questionFocused = false
                    if isResponding { answerTask?.cancel() }
                    else if hasQuestion { submitQuestion() }
                    else { showLiveSession = true }
                } label: {
                    Image(systemName: composerButtonSymbol)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(composerButtonColor, in: Circle())
                }
                .disabled(!settings.hasAPIKey)
                .accessibilityLabel(composerButtonLabel)
                .accessibilityIdentifier(hasQuestion || isResponding ? "sendAssistantQuestion" : "gptLiveButton")
            }
            Text("AI can make mistakes. Verify allergens, kosher certification, doneness, and food-safety guidance.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var canSubmit: Bool {
        settings.hasAPIKey && !isResponding && hasQuestion
    }

    private var hasQuestion: Bool {
        !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var composerButtonSymbol: String {
        if isResponding { return "stop.fill" }
        return hasQuestion ? "arrow.up" : "waveform"
    }

    private var composerButtonLabel: String {
        if isResponding { return "Stop answer" }
        return hasQuestion ? "Send question" : "Start GPT Live conversation"
    }

    private var composerButtonColor: Color {
        settings.hasAPIKey ? TablekeepTheme.paprika : Color.secondary
    }

    private var suggestedQuestions: [String] {
        var values: [String] = []
        if let index = focusedStepIndex,
           recipe.payload.steps.indices.contains(index) {
            values.append("Mark this step as done.")
            if recipe.payload.steps[index].durationSeconds != nil {
                values.append("Start the timer for this step.")
            }
            values.append("Explain the current step and tell me what to watch for.")
        }
        if let interpretation = recipe.payload.interpretations?.first {
            values.append("The card says “\(interpretation.sourceText)”. What does it most likely mean here?")
        }
        if let ingredient = recipe.payload.ingredients.first?.name, !ingredient.isEmpty {
            values.append("I don’t have \(ingredient). What can I use instead?")
        }
        values.append("Explain the measurements in this recipe.")
        values.append("What can I prepare ahead of time?")
        return Array(values.prefix(4))
    }

    private func submitQuestion() {
        submit(question)
    }

    private func submit(_ rawQuestion: String) {
        let cleaned = rawQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard settings.hasAPIKey, !isResponding, !cleaned.isEmpty else { return }

        let priorMessages = messages
        question = ""
        let userMessage = RecipeAssistantMessage(role: .user, text: cleaned)
        let assistantMessage = RecipeAssistantMessage(role: .assistant, text: "")
        messages.append(userMessage)
        messages.append(assistantMessage)
        persistMessages(excludingEmpty: true)
        isResponding = true

        answerTask = Task {
            await receiveAnswer(question: cleaned, history: priorMessages, messageID: assistantMessage.id)
        }
    }

    @MainActor
    private func receiveAnswer(question: String, history: [RecipeAssistantMessage], messageID: UUID) async {
        defer {
            isResponding = false
            answerTask = nil
        }

        do {
            var exchanges: [CookingAssistantToolExchange] = []
            let executor = CookingAssistantToolExecutor(recipe: recipe, timerManager: timerManager, modelContext: modelContext)
            for turnNumber in 0..<5 {
                try Task.checkCancellation()
                let completedNumbers = recipe.payload.steps.enumerated().compactMap {
                    recipe.isStepCompleted($0.element.id) ? $0.offset + 1 : nil
                }
                let turn = try await AIService.shared.cookingAssistantTurn(
                    recipe: recipe.payload,
                    activeServingCount: recipe.activeServingCount,
                    completedStepNumbers: completedNumbers,
                    focusedStepNumber: focusedStepIndex.map { $0 + 1 },
                    history: history,
                    question: question,
                    exchanges: exchanges,
                    key: settings.apiKey,
                    endpoint: settings.customEndpoint,
                    model: settings.aiModel
                )
                if turn.calls.isEmpty {
                    guard !turn.text.isEmpty,
                          let index = messages.firstIndex(where: { $0.id == messageID }) else {
                        throw AIServiceError.invalidResponse
                    }
                    messages[index].text = turn.text
                    break
                }
                for call in turn.calls {
                    let output = await executor.execute(call)
                    exchanges.append(CookingAssistantToolExchange(call: call, output: output))
                }
                if turnNumber == 4 { throw AIServiceError.invalidResponse }
            }
            guard let finished = messages.first(where: { $0.id == messageID }), !finished.text.isEmpty else {
                throw AIServiceError.invalidResponse
            }
            persistMessages(excludingEmpty: true)
        } catch is CancellationError {
            persistMessages(excludingEmpty: true)
        } catch {
            messages.removeAll { $0.id == messageID && $0.text.isEmpty }
            persistMessages(excludingEmpty: true)
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func persistMessages(excludingEmpty: Bool) {
        recipe.assistantMessages = excludingEmpty ? messages.filter { !$0.text.isEmpty } : messages
        try? modelContext.save()
    }

    @MainActor
    private func clearConversation() {
        answerTask?.cancel()
        messages = []
        recipe.assistantMessages = []
        try? modelContext.save()
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.2)) {
            if let id = messages.last?.id { proxy.scrollTo(id, anchor: .bottom) }
            else { proxy.scrollTo("thinking", anchor: .bottom) }
        }
    }
}

private struct AssistantMessageBubble: View {
    let message: RecipeAssistantMessage

    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 44) }
            VStack(alignment: .leading, spacing: 5) {
                Text(message.role == .user ? "You" : "Tablekeep AI")
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                if message.role == .assistant {
                    Text(renderedAssistantText)
                        .textSelection(.enabled)
                } else {
                    Text(verbatim: message.text.isEmpty ? " " : message.text)
                        .textSelection(.enabled)
                }
            }
            .padding(12)
            .background(
                message.role == .user ? TablekeepTheme.paprika.opacity(0.15) : TablekeepTheme.paper.opacity(0.8),
                in: RoundedRectangle(cornerRadius: 16)
            )
            if message.role == .assistant { Spacer(minLength: 44) }
        }
        .frame(maxWidth: .infinity)
    }

    private var renderedAssistantText: AttributedString {
        AssistantMarkdownRenderer.render(message.text)
    }
}

enum AssistantMarkdownRenderer {
    static func render(_ source: String) -> AttributedString {
        let normalized = normalizeBlocks(source)
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        if let rendered = try? AttributedString(markdown: normalized, options: options) {
            return rendered
        }
        return AttributedString(normalized.replacingOccurrences(of: "**", with: ""))
    }

    static func normalizeBlocks(_ source: String) -> String {
        source
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\t", with: "    ")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(normalizeLine)
            .joined(separator: "\n")
    }

    private static func normalizeLine(_ line: Substring) -> String {
        let value = String(line)
        let indentation = String(value.prefix { $0 == " " })
        var content = String(value.dropFirst(indentation.count))

        if content.hasPrefix("```") || content.hasPrefix("~~~") { return "" }

        if content.first == "#" {
            let markerCount = content.prefix { $0 == "#" }.count
            let markerEnd = content.index(content.startIndex, offsetBy: markerCount)
            if markerCount <= 6, markerEnd < content.endIndex, content[markerEnd] == " " {
                content = "**" + content[content.index(after: markerEnd)...] + "**"
            }
        } else if content.hasPrefix("- ") || content.hasPrefix("* ") || content.hasPrefix("+ ") {
            content = "• " + content.dropFirst(2)
        } else if content.hasPrefix("> ") {
            content = "│ " + content.dropFirst(2)
        }

        return indentation + content
    }
}
