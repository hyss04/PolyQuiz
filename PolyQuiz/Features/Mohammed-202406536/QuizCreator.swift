//
//  QuizCreator.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import SwiftUI
import PhotosUI

/// The categories a quiz can have.
enum CreatorCategory: String, CaseIterable, Identifiable, Codable {
    // the same names as QuizCategory.all and Rooms, so approved quizzes are found there
    case general = "General Knowledge"
    case bahrain = "Bahrain"
    case science = "Science"

    var id: Self { self }
}

/// How hard the quiz is.
enum CreatorDifficulty: String, CaseIterable, Identifiable, Codable {
    case easy = "Easy"
    case medium = "Medium"
    case hard = "Hard"

    var id: Self { self }
}

/// One question of a quiz.
struct CreatorQuestion: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var text: String
    var options: [String]
    var correctIndex: Int
    var explanation: String? = nil
    var imageData: Data? = nil
    var isFlagged = false              // flagged questions are not used in games
}

extension CreatorQuestion {
    /// A question made by the AI Generator.
    init(_ question: PolyGeneratedQuestion) {
        self.init(id: question.id.uuidString, text: question.prompt, options: question.options,
                  correctIndex: question.correctIndex,
                  explanation: question.explanation.isEmpty ? nil : question.explanation)
    }
}

/// A quiz that is not finished yet.
struct CreatorDraft: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var name: String
    var category: CreatorCategory
    var difficulty: CreatorDifficulty
    var secondsPerQuestion: Int
    var questions: [CreatorQuestion]
    var isAIGenerated = false          // shows the "AI-generated" badge to the admin
}

/// The screen where a quiz is created or edited.
struct QuizCreator: View {
    @Environment(\.dismiss) private var dismiss

    /// Stays the same if Submit is pressed again after an error, so no quiz is saved twice.
    @State private var quizID: String
    @State private var name: String
    @State private var category: CreatorCategory
    @State private var difficulty: CreatorDifficulty
    @State private var secondsPerQuestion: Double
    @State private var questions: [CreatorQuestion]

    @State private var showingQuestionSheet = false
    @State private var showingAIGenerator = false
    @State private var editingQuestion: CreatorQuestion?
    @State private var isSubmitting = false
    @Environment(SessionStore.self) private var session: SessionStore?     // nil in previews
    @State private var isSent: Bool            // waiting for the admin, so nothing can be changed
    @State private var isAIGenerated: Bool
    @State private var showErrors = false
    @State private var banner: GameBanner?

    private let isNew: Bool
    /// Set when the admin edits a quiz: the changes go back to the review page.
    private let onSave: ((CreatorDraft) -> Void)?

    init(editing: CreatorDraft? = nil, isSent: Bool = false, onSave: ((CreatorDraft) -> Void)? = nil) {
        isNew = editing == nil
        self.onSave = onSave
        _isSent = State(initialValue: isSent)
        _isAIGenerated = State(initialValue: editing?.isAIGenerated ?? false)
        _quizID = State(initialValue: editing?.id ?? UUID().uuidString)
        _name = State(initialValue: editing?.name ?? "")
        _category = State(initialValue: editing?.category ?? .bahrain)
        _difficulty = State(initialValue: editing?.difficulty ?? .medium)
        _secondsPerQuestion = State(initialValue: Double(editing?.secondsPerQuestion ?? 20))
        _questions = State(initialValue: editing?.questions ?? [])
    }

    private var seconds: Int { Int(secondsPerQuestion) }
    private var isLocked: Bool { isSent || isSubmitting }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Group {
                    titleField
                    categoryField
                    difficultyField
                }
                .disabled(isLocked)
                questionsSection              // can still be scrolled when the quiz is sent
                Group {
                    actionButtons
                    timeSlider
                }
                .disabled(isLocked)
                submitButton
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .gameNavBar(isNew ? "Create Quiz" : "Edit Quiz")
        .gameBanner($banner)
        .sheet(isPresented: $showingQuestionSheet) {
            AddQuestionView(editing: editingQuestion) { saved in
                if let index = questions.firstIndex(where: { $0.id == saved.id }) {
                    questions[index] = saved
                } else {
                    questions.append(saved)
                }
            }
            .presentationDetents([.large])
            .presentationBackground(Theme.sheet)
        }
        .fullScreenCover(isPresented: $showingAIGenerator) {
            PolyAIGeneratorView { generated in
                questions += generated.map { CreatorQuestion($0) }
                isAIGenerated = true
            }
        }
    }

    private var submitButton: some View {
        Button(submitTitle, action: submit)
            .buttonStyle(QuizButtonStyle(fill: isSent ? Theme.muted : Theme.action,
                                         textColor: isSent ? Theme.ink : .white))
            .disabled(isSubmitting || isSent)
    }

    /// Admins review quizzes, so their own are published at once.
    private var isAdmin: Bool { session?.user?.userRole == .Admin }

    private var submitTitle: String {
        if isSent { return isAdmin ? "Published" : "Sent to admin" }
        if isSubmitting { return "Submitting..." }
        guard onSave == nil else { return "Save Changes" }
        return isAdmin ? "Publish Quiz" : "Submit for Admin Review"
    }

    private var titleMissing: Bool { name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Rooms can only play questions with options, so "Type answer" does not count.
    private var tooFewQuestions: Bool { questions.filter { $0.options.count >= 2 }.count < 5 }

    /// Sends the quiz to an admin, or shows what is missing.
    private func submit() {
        guard !titleMissing, !tooFewQuestions else {
            withAnimation { showErrors = true }
            return
        }
        let draft = CreatorDraft(id: quizID, name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                              category: category, difficulty: difficulty, secondsPerQuestion: seconds,
                              questions: questions, isAIGenerated: isAIGenerated)
        if let onSave {
            onSave(draft)
            dismiss()
            return
        }
        isSubmitting = true
        Task {
            do {
                try await CreatorQuizStore.submit(draft, publishNow: isAdmin)
                isSent = true
                banner = isAdmin
                    ? GameBanner(title: "Quiz published", message: "Players can choose it now.")
                    : GameBanner(title: "Quiz submitted", message: "You can follow its status in My Quizzes.")
            } catch {
                banner = GameBanner(title: "Could not submit", message: error.localizedDescription, style: .error)
            }
            isSubmitting = false
        }
    }

    /// The name of the quiz.
    private var titleField: some View {
        field("Title") {
            TextField("Quiz title", text: $name)
                .textInputAutocapitalization(.words)
                .modifier(BorderedBox(isError: showErrors && titleMissing))
            if showErrors && titleMissing {
                errorLabel("Enter a quiz title")
            }
        }
    }

    /// Menu with the categories.
    private var categoryField: some View {
        field("Category") {
            Menu {
                Picker("Category", selection: $category) {
                    ForEach(CreatorCategory.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
            } label: {
                HStack {
                    Text(category.rawValue)
                    Spacer()
                    Image(systemName: "chevron.down")
                }
                .font(.subheadline)
                .foregroundStyle(Theme.ink)
                .modifier(BorderedBox())
            }
            .accessibilityLabel("Category, \(category.rawValue)")
        }
    }

    /// Easy, Medium or Hard.
    private var difficultyField: some View {
        field("Difficulty") {
            HStack(spacing: 8) {
                ForEach(CreatorDifficulty.allCases) { level in
                    Button { difficulty = level } label: {
                        Text(level.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(difficulty == level ? Theme.onSelected : Theme.ink)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 36)
                            .background(difficulty == level ? Theme.selected : Theme.surface, in: Capsule())
                            .overlay(Capsule().stroke(Theme.outline, lineWidth: Theme.border))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(difficulty == level ? .isSelected : [])
                }
            }
        }
    }

    /// The questions so far, and a hint when there are too few.
    private var questionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Questions (\(questions.count))")
                    .font(.headline)
                Spacer()
                statusBadge
            }

            if questions.isEmpty {
                Text("No questions yet. Add at least 5.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else if questions.count <= 2 {
                questionRows
            } else {
                // about 2 questions are visible, the rest scroll
                ScrollView { questionRows.padding(1) }
                    .frame(height: 126)
                Text("Showing 2 of \(questions.count) · scroll for more")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }

            if showErrors && tooFewQuestions {
                errorLabel("Add at least 5 multiple choice or True / False questions. Type answer can't be played in Rooms yet.")
            }
        }
    }

    private var questionRows: some View {
        VStack(spacing: 8) {
            ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
                questionRow(index: index, question: question)
            }
        }
    }

    private var statusBadge: some View {
        CreatorBadge(text: isSent ? (isAdmin ? "Live" : "Pending review") : "Draft",
                  fill: isSent ? (isAdmin ? Theme.success : Theme.warning) : Theme.surface,
                  textColor: isSent ? (isAdmin ? .white : .black) : Theme.ink)
    }

    private func errorLabel(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.circle")
            .font(.caption)
            .foregroundStyle(Theme.danger)
    }

    /// One question in the list, with Edit and Delete.
    private func questionRow(index: Int, question: CreatorQuestion) -> some View {
        let kind = question.options == ["True", "False"]
            ? "True / False"
            : question.options.count == 1 ? "Type answer" : "\(question.options.count) options"

        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(question.text)
                    .font(.caption.bold())
                    .lineLimit(2)
                Text("\(kind) · \(seconds)s")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                editingQuestion = question
                showingQuestionSheet = true
            } label: {
                Image(systemName: "pencil")
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Edit question \(index + 1)")

            Button {
                withAnimation { questions.removeAll { $0.id == question.id } }
            } label: {
                Image(systemName: "xmark")
                    .foregroundStyle(Theme.danger)
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Delete question \(index + 1)")
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .foregroundStyle(Theme.ink)
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .padding(.vertical, 6)
        .background(Theme.surface, in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8)
            .stroke(Theme.outline, lineWidth: Theme.border))
    }

    /// Add a question by hand or with AI.
    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button("+ Add Question") {
                editingQuestion = nil
                showingQuestionSheet = true
            }
            .buttonStyle(.quizSecondary)

            Button("Generate with AI") { showingAIGenerator = true }
                .buttonStyle(QuizButtonStyle(fill: Theme.cyan, textColor: Theme.navy))
        }
    }

    /// Seconds the player gets for each question.
    private var timeSlider: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Time per question: \(seconds)s")
                .font(.caption)
                .foregroundStyle(.secondary)
            Slider(value: $secondsPerQuestion, in: 10...60, step: 5)
                .tint(Theme.action)
                .accessibilityLabel("Time per question")
                .accessibilityValue("\(seconds) seconds")
        }
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            content()
        }
    }
}

/// The three kinds of question.
enum CreatorQuestionType: String, CaseIterable, Identifiable {
    case multipleChoice = "Multiple choice"
    case trueFalse = "True / False"
    case typeAnswer = "Type answer"

    var id: Self { self }
}

/// Sheet where one question is written or changed.
struct AddQuestionView: View {
    @Environment(\.dismiss) private var dismiss

    private let editing: CreatorQuestion?
    var onSave: (CreatorQuestion) -> Void

    @State private var type: CreatorQuestionType
    @State private var questionText: String
    @State private var options: [String]          // multiple choice
    @State private var correctIndex: Int?         // multiple choice
    @State private var trueFalseIndex: Int?       // 0 = True, 1 = False
    @State private var typedAnswer: String
    @State private var explanation: String        // true / false
    @State private var imageData: Data?
    @State private var photoItem: PhotosPickerItem?

    private let letters = ["A", "B", "C", "D"]
    private let trueFalseOptions = ["True", "False"]

    init(editing: CreatorQuestion? = nil, onSave: @escaping (CreatorQuestion) -> Void) {
        self.editing = editing
        self.onSave = onSave

        let isTrueFalse = editing?.options == ["True", "False"]
        let isTyped = editing?.options.count == 1
        _type = State(initialValue: isTrueFalse ? .trueFalse : isTyped ? .typeAnswer : .multipleChoice)
        _typedAnswer = State(initialValue: isTyped ? editing?.options[0] ?? "" : "")
        _questionText = State(initialValue: editing?.text ?? "")
        _options = State(initialValue: isTrueFalse || isTyped ? ["", "", "", ""] : editing?.options ?? ["", "", "", ""])
        _correctIndex = State(initialValue: isTrueFalse || isTyped ? nil : editing?.correctIndex)
        _trueFalseIndex = State(initialValue: isTrueFalse ? editing?.correctIndex : nil)
        _imageData = State(initialValue: editing?.imageData)
        _explanation = State(initialValue: editing?.explanation ?? "")
    }

    /// True when the question can be played.
    private var isValid: Bool {
        guard !questionText.trimmingCharacters(in: .whitespaces).isEmpty else { return false }

        switch type {
        case .multipleChoice:
            return correctIndex != nil
                && options.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        case .trueFalse:
            return trueFalseIndex != nil
        case .typeAnswer:
            return !typedAnswer.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(editing == nil ? "Add question" : "Edit question")
                    .font(.title3.bold())
                    .padding(.top, 24)

                typePicker

                switch type {
                case .multipleChoice:
                    questionField
                    multipleChoiceSection
                case .trueFalse:
                    questionField
                    trueFalseSection
                    extrasSection
                case .typeAnswer:
                    questionField
                    typeAnswerSection
                }

                actionButtons
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .presentationDragIndicator(.visible)
        .onChange(of: photoItem) { _, item in
            loadImage(from: item)
        }
    }

    // MARK: - Type buttons

    private var typePicker: some View {
        HStack(spacing: 0) {
            ForEach(CreatorQuestionType.allCases) { item in
                Button {
                    type = item
                } label: {
                    Text(item.rawValue)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(type == item ? Theme.onSelected : Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(type == item ? Theme.selected : .clear,
                                    in: .rect(cornerRadius: 10))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(type == item ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Theme.ink.opacity(0.1), in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(Theme.outline, lineWidth: Theme.border))
    }

    // MARK: - Sections

    private var questionField: some View {
        VStack(alignment: .leading, spacing: 6) {
            label("Question")
            TextField("Type your question", text: $questionText)
                .modifier(BorderedBox())
        }
    }

    /// Four options; one is marked as correct.
    private var multipleChoiceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("Options (select the correct one)")

            ForEach(0..<4, id: \.self) { i in
                HStack(spacing: 12) {
                    Button { correctIndex = i } label: {
                        radio(isOn: correctIndex == i)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Option \(letters[i]) is the correct answer")
                    .accessibilityAddTraits(correctIndex == i ? .isSelected : [])

                    TextField("Option \(letters[i])", text: $options[i])
                }
                .modifier(BorderedBox(isSelected: correctIndex == i))
            }
        }
    }

    /// Choose True or False.
    private var trueFalseSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("Correct answer")

            ForEach(0..<2, id: \.self) { i in
                Button { trueFalseIndex = i } label: {
                    HStack(spacing: 12) {
                        radio(isOn: trueFalseIndex == i)
                        Text(trueFalseOptions[i])
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                    }
                    .modifier(BorderedBox(isSelected: trueFalseIndex == i))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(trueFalseIndex == i ? .isSelected : [])
            }
        }
    }

    private var typeAnswerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            label("Answer")
            TextField("Type the answer", text: $typedAnswer)
                .modifier(BorderedBox())
        }
    }

    /// Optional explanation and picture.
    private var extrasSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                label("Explanation (optional)")
                TextField("Why is this the answer?", text: $explanation, axis: .vertical)
                    .modifier(BorderedBox())
            }

            PhotosPicker(selection: $photoItem, matching: .images) {
                Label(imageData == nil ? "Add image (optional)" : "Change image",
                      systemImage: "photo")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.navyLink)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .overlay(RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.navyLink, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)

            if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 160)

                Button("Remove image", role: .destructive) {
                    self.imageData = nil
                    photoItem = nil
                }
                .font(.caption)
            }
        }
    }

    /// Add (or Save) and Cancel.
    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button(editing == nil ? "Add" : "Save", action: save)
                .buttonStyle(.quizPrimary)
                .disabled(!isValid)

            Button("Cancel") { dismiss() }
                .buttonStyle(.quizSecondary)
        }
        .padding(.top, 8)
    }

    // MARK: - Helpers

    private func label(_ title: String) -> some View {
        Text(title).font(.caption).foregroundStyle(.secondary)
    }

    private func radio(isOn: Bool) -> some View {
        Image(systemName: isOn ? "largecircle.fill.circle" : "circle")
            .font(.title3)
            .foregroundStyle(isOn ? Theme.navy : Theme.ink)
    }

    /// Gives the finished question back to the quiz.
    private func save() {
        let isTrueFalse = type == .trueFalse
        let isTyped = type == .typeAnswer
        guard isValid, let correct = isTyped ? 0 : isTrueFalse ? trueFalseIndex : correctIndex else { return }

        var question = CreatorQuestion(
            id: editing?.id ?? UUID().uuidString,
            text: questionText.trimmingCharacters(in: .whitespaces),
            options: isTyped
                ? [typedAnswer.trimmingCharacters(in: .whitespaces)]
                : isTrueFalse
                ? trueFalseOptions
                : options.map { $0.trimmingCharacters(in: .whitespaces) },
            correctIndex: correct)

        question.imageData = isTrueFalse ? imageData : nil
        let why = explanation.trimmingCharacters(in: .whitespacesAndNewlines)
        question.explanation = isTrueFalse && !why.isEmpty ? why : nil

        onSave(question)
        dismiss()
    }

    /// Loads the chosen picture and makes it small enough for Firestore.
    private func loadImage(from item: PhotosPickerItem?) {
        guard let item else { return }

        Task {
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else { return }

            // Shrink big photos so the quiz stays small
            let scale = min(1, 800 / max(image.size.width, image.size.height))
            let size = CGSize(width: image.size.width * scale,
                              height: image.size.height * scale)
            imageData = image.preparingThumbnail(of: size)?.jpegData(compressionQuality: 0.7)
        }
    }
}

/// White box with a border, blue when selected.
private struct BorderedBox: ViewModifier {
    var isSelected = false
    var isError = false

    /// Padding, fill and border.
    func body(content: Content) -> some View {
        content
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 8).fill(Theme.surface)
                if isSelected {
                    RoundedRectangle(cornerRadius: 8).fill(Theme.cyan.opacity(0.15))
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(isError ? Theme.danger : Theme.outline, lineWidth: Theme.border))
    }
}

/// The buttons of the quiz screens.
private struct QuizButtonStyle: ButtonStyle {
    var fill: Color
    var textColor: Color
    @Environment(\.isEnabled) private var isEnabled

    /// Pressed and disabled buttons look lighter.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(fill, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(Theme.outline, lineWidth: Theme.border))
            .background(RoundedRectangle(cornerRadius: 10)
                .fill(Theme.shadow)
                .offset(x: 3, y: 4))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.5)
    }
}

private extension ButtonStyle where Self == QuizButtonStyle {
    static var quizPrimary: QuizButtonStyle { .init(fill: Theme.action, textColor: .white) }
    static var quizSecondary: QuizButtonStyle { .init(fill: Theme.surface, textColor: .navyLink) }
}

#Preview("Create Quiz") {
    NavigationStack {
        QuizCreator()
    }
}

#Preview("Sent to admin") {
    NavigationStack {
        QuizCreator(editing: SubmittedQuiz.sample(.pending).draft, isSent: true)
    }
}

#Preview("Add question") {
    AddQuestionView { _ in }
}
