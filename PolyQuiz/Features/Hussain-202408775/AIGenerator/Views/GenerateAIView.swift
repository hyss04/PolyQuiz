import SwiftUI
import Combine

struct PolyAIGeneratorView: View {
    @StateObject private var viewModel = PolyAIGeneratorViewModel()
    var onAddQuestions: ([PolyGeneratedQuestion]) -> Void = { _ in }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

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
                    get: { viewModel.savedToastMessage != nil },
                    set: { if !$0 { viewModel.savedToastMessage = nil } }
                )
            ) {
                Button("OK") { viewModel.savedToastMessage = nil }
            } message: {
                Text(viewModel.savedToastMessage ?? "")
            }
        }
    }

    private var setupForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Topic").font(.subheadline.bold())
                    TextField("e.g. History of Bahrain", text: $viewModel.topic)
                        .padding(12)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black, lineWidth: 1.5))
                    if let msg = viewModel.validationMessage {
                        Text("! \(msg)").font(.caption.bold()).foregroundStyle(.red)
                    }
                }

                HStack {
                    Text("Number of questions").font(.subheadline.bold())
                    Spacer()
                    Text("Max 20 per request").font(.caption).foregroundStyle(.secondary)
                }
                Stepper("\(viewModel.questionCount) questions", value: $viewModel.questionCount, in: 1...20)
                    .padding(12)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black, lineWidth: 1.5))

                Text("Difficulty").font(.subheadline.bold())
                Picker("Difficulty", selection: $viewModel.difficulty) {
                    ForEach(AIDifficultyOption.allCases) { d in
                        Text(d.rawValue).tag(d)
                    }
                }
                .pickerStyle(.segmented)

                Toggle("Include answer explanations", isOn: $viewModel.includeExplanations)
                    .padding(12)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black, lineWidth: 1.5))

                Toggle("Simulate partial AI response (demo)", isOn: $viewModel.simulatePartialResult)
                    .font(.caption)

                Button {
                    viewModel.generate()
                } label: {
                    Text("Generate Questions")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color(red: 0.11, green: 0.17, blue: 0.36))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.black, lineWidth: 1.8))
                }
                .padding(.top, 6)
            }
            .padding(16)
        }
    }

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
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.black, lineWidth: 2))
            .padding(32)
        }
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text("Couldn't generate questions").font(.headline)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Try again") {
                viewModel.simulateError = false
                viewModel.generate()
            }
            .buttonStyle(.borderedProminent)
            Button("Back to setup") {
                viewModel.phase = .setup
            }
        }
        .padding(24)
    }

    private var reviewView: some View {
        VStack(spacing: 10) {
            if viewModel.hasPartialResult {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                    Text("Only \(viewModel.usableCount) of \(viewModel.questionCount) questions were usable. Regenerate or remove extras.")
                        .font(.caption.weight(.semibold))
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.yellow.opacity(0.35))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black, lineWidth: 1.5))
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
                                        .foregroundStyle(.black)
                                }
                                Text(q.prompt).font(.subheadline.bold())
                                Spacer()
                                if q.isAIGenerated {
                                    Text("AI")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.cyan.opacity(0.35))
                                        .clipShape(Capsule())
                                }
                            }

                            if !q.explanation.isEmpty {
                                Text("Explanation: \(q.explanation)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            HStack(spacing: 12) {
                                Button("Edit") { viewModel.editingQuestion = q }
                                Button("Regenerate") { viewModel.regenerateSingleQuestion(id: q.id) }
                                Spacer()
                                Button("Remove", role: .destructive) { viewModel.confirmDelete(q) }
                            }
                            .font(.caption.bold())
                            .disabled(viewModel.regeneratingQuestionID == q.id)
                        }
                        .padding(12)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.black, lineWidth: 1.5))
                    }
                }
                .padding(.horizontal, 16)
            }

            HStack(spacing: 10) {
                Button("Back") { viewModel.phase = .setup }
                    .buttonStyle(.bordered)
                Button("Add Selected (\(viewModel.selectedCount))") {
                    viewModel.addSelectedQuestions(onCommit: onAddQuestions)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color(red: 0.11, green: 0.17, blue: 0.36))
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .disabled(viewModel.selectedCount == 0)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }
}

struct EditGeneratedQuestionSheet: View {
    @State var question: PolyGeneratedQuestion
    let onSave: (PolyGeneratedQuestion) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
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
                }
            }
        }
    }
}

#Preview {
    PolyAIGeneratorView()
}
