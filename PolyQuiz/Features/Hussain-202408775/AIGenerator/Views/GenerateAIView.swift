import SwiftUI
import Combine

/// Makes quiz questions about any topic with AI.
struct PolyAIGeneratorView: View {
    @StateObject private var viewModel = PolyAIGeneratorViewModel()
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    /// Set when another screen wants the questions (e.g. Create Quiz). Without it, they are sent to the admin.
    var onAddQuestions: (([PolyGeneratedQuestion]) -> Void)?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                switch viewModel.phase {
                case .setup, .generating:
                    setupForm
                case .error(let message):
                    errorView(message)
                case .review:
                    reviewView
                }

                if viewModel.phase == .generating {
                    generatingOverlay
                }
            }
            .navigationTitle("Generate with AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        viewModel.cancelGeneration()
                        dismiss()
                    }
                }
            }
            .sheet(item: $viewModel.editingQuestion) { question in
                EditGeneratedQuestionSheet(question: question) { updated in
                    viewModel.saveEditedQuestion(updated)
                }
            }
            .confirmationDialog(
                "Remove this question?",
                isPresented: Binding(
                    get: { viewModel.pendingDeleteQuestion != nil },
                    set: { if !$0 { viewModel.pendingDeleteQuestion = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Remove", role: .destructive) {
                    viewModel.performDelete()
                }
                Button("Keep", role: .cancel) {
                    viewModel.pendingDeleteQuestion = nil
                }
            } message: {
                Text("This question will be removed from the generated list.")
            }
            .alert(
                "Saved",
                isPresented: Binding(
                    get: { viewModel.savedMessage != nil },
                    set: { if !$0 { viewModel.savedMessage = nil } }
                )
            ) {
                Button("OK") { dismiss() }
            } message: {
                Text(viewModel.savedMessage ?? "")
            }
            .alert(
                "Something went wrong",
                isPresented: Binding(
                    get: { viewModel.errorMessage != nil },
                    set: { if !$0 { viewModel.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
    }

    /// Topic, number of questions, difficulty and explanations.
    private var setupForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Topic").font(.subheadline.bold())
                    TextField("e.g. History of Bahrain", text: $viewModel.topic)
                        .padding(12)
                        .background(Theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.outline, lineWidth: 1.5))
                    if let msg = viewModel.validationMessage {
                        Text("! \(msg)").font(.caption.bold()).foregroundStyle(Theme.danger)
                    }
                }

                HStack {
                    Text("Category").font(.subheadline.bold())
                    Spacer()
                    Picker("Category", selection: $viewModel.category) {
                        ForEach(QuizCategory.all, id: \.self) { Text($0).tag($0) }
                    }
                    .tint(Theme.ink)
                }

                HStack {
                    Text("Number of questions").font(.subheadline.bold())
                    Spacer()
                    Text("Max 20 per request").font(.caption).foregroundStyle(.secondary)
                }
                Stepper("\(viewModel.questionCount) questions", value: $viewModel.questionCount, in: 1...20)
                    .padding(12)
                    .background(Theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.outline, lineWidth: 1.5))

                Text("Difficulty").font(.subheadline.bold())
                Picker("Difficulty", selection: $viewModel.difficulty) {
                    ForEach(AIDifficultyOption.allCases) { d in
                        Text(d.rawValue).tag(d)
                    }
                }
                .pickerStyle(.segmented)

                Toggle("Include answer explanations", isOn: $viewModel.includeExplanations)
                    .tint(Theme.action)
                    .padding(12)
                    .background(Theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.outline, lineWidth: 1.5))

                Button {
                    viewModel.generate()
                } label: {
                    Text("Generate Questions")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Theme.action)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.outline, lineWidth: 1.8))
                }
                .padding(.top, 6)
            }
            .padding(16)
        }
    }

    /// Shown while the AI is working.
    private var generatingOverlay: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView().scaleEffect(1.3)
                Text("Generating \(viewModel.questionCount) questions...")
                    .font(.headline)
                Text("Topic: \(viewModel.topic)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Cancel") {
                    viewModel.cancelGeneration()
                }
                .buttonStyle(.bordered)
            }
            .padding(24)
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.outline, lineWidth: 2))
            .padding(32)
        }
    }

    /// Shown when the AI failed, with a button to try again.
    private func errorView(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(Theme.warning)
            Text("Couldn't generate questions").font(.headline)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Try again") {
                viewModel.generate()
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.action)
            Button("Back to setup") {
                viewModel.phase = .setup
            }
        }
        .padding(24)
    }

    /// The new questions: edit, replace or delete, then use them.
    private var reviewView: some View {
        VStack(spacing: 10) {
            if viewModel.missingCount > 0 {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                    Text("\(viewModel.missingCount) of the questions you asked for weren't usable, so they were left out.")
                        .font(.caption.weight(.semibold))
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.warning.opacity(0.25))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.outline, lineWidth: 1.5))
                .padding(.horizontal, 16)
            }

            HStack {
                Text("\(viewModel.questions.count) generated • \(viewModel.selectedCount) selected")
                    .font(.subheadline.bold())
                Spacer()
                Button("Select all") { viewModel.toggleSelectAll() }
                    .font(.subheadline.bold())
            }
            .padding(.horizontal, 16)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(viewModel.questions) { q in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top) {
                                Button {
                                    viewModel.toggleSelection(for: q.id)
                                } label: {
                                    Image(systemName: q.isSelected ? "checkmark.square.fill" : "square")
                                        .foregroundStyle(Theme.ink)
                                }
                                Text(q.prompt).font(.subheadline.bold())
                                Spacer()
                                if q.isAIGenerated {
                                    Text("AI")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Theme.cyan.opacity(0.35))
                                        .clipShape(Capsule())
                                }
                            }

                            ForEach(q.options.indices, id: \.self) { idx in
                                Label(q.options[idx],
                                      systemImage: idx == q.correctIndex ? "checkmark.circle.fill" : "circle")
                                    .font(.caption)
                                    .foregroundStyle(idx == q.correctIndex ? Theme.success : Theme.ink)
                            }

                            if !q.explanation.isEmpty {
                                Text("Explanation: \(q.explanation)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            HStack(spacing: 12) {
                                Button("Edit") { viewModel.editingQuestion = q }
                                Button(viewModel.regeneratingQuestionID == q.id ? "Regenerating..." : "Regenerate") {
                                    Task { await viewModel.regenerateSingleQuestion(id: q.id) }
                                }
                                Spacer()
                                Button("Remove", role: .destructive) { viewModel.confirmDelete(q) }
                            }
                            .font(.caption.bold())
                            .disabled(viewModel.regeneratingQuestionID != nil)
                        }
                        .padding(12)
                        .background(Theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.outline, lineWidth: 1.5))
                    }
                }
                .padding(.horizontal, 16)
            }

            HStack(spacing: 10) {
                Button("Back") { viewModel.phase = .setup }
                    .buttonStyle(.bordered)
                Button(submitTitle) { submit() }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Theme.action)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .disabled(viewModel.selectedCount == 0 || viewModel.isSaving || viewModel.regeneratingQuestionID != nil)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }
}

private extension PolyAIGeneratorView {
    var submitTitle: String {
        if viewModel.isSaving { return "Saving..." }
        if onAddQuestions != nil { return "Add Selected (\(viewModel.selectedCount))" }
        // an admin's quiz doesn't need a review
        return (session.user?.userRole == .Admin ? "Publish Quiz" : "Submit for Review") + " (\(viewModel.selectedCount))"
    }

    func submit() {
        if let onAddQuestions {
            onAddQuestions(viewModel.questions.filter(\.isSelected))
            dismiss()
        } else if let user = session.user {
            Task { await viewModel.submitSelected(creatorId: user.id, creatorName: user.name,
                                                      isAdmin: user.userRole == .Admin) }
        }
    }
}

/// Sheet to correct one question by hand.
struct EditGeneratedQuestionSheet: View {
    @State var question: PolyGeneratedQuestion
    let onSave: (PolyGeneratedQuestion) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section("Question") {
                    TextField("Prompt", text: $question.prompt)
                }
                Section("Options") {
                    ForEach(question.options.indices, id: \.self) { idx in
                        HStack {
                            Image(systemName: question.correctIndex == idx ? "checkmark.circle.fill" : "circle")
                                .onTapGesture { question.correctIndex = idx }
                            TextField("Option \(idx + 1)", text: $question.options[idx])
                        }
                    }
                }
                Section("Explanation") {
                    TextField("Explanation", text: $question.explanation)
                }
                }
                .listRowBackground(Theme.surface)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Edit question")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(question)
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
        }
    }

    private var isValid: Bool {
        !question.prompt.trimmingCharacters(in: .whitespaces).isEmpty
            && question.options.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }
}

#Preview {
    PolyAIGeneratorView()
        .environment(SessionStore.preview)
}
