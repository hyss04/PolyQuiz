import Foundation
import FirebaseFirestore

/// Saves a finished quiz. A protocol, so tests can use a fake one.
protocol PolyQuizSubmitting {
    func submit(_ quiz: Quiz, publishNow: Bool) async throws
}

/// Saves a quiz in Firestore `quizzes`. It starts as Pending until an admin approves it.
/// An admin's own quiz (`publishNow`) goes live straight away.
final class FirestoreQuizSubmissionService: PolyQuizSubmitting {
    func submit(_ quiz: Quiz, publishNow: Bool) async throws {
        var data = try Firestore.Encoder().encode(quiz)
        // The security rules check the owner under this name.
        data["creatorID"] = quiz.creatorId
        data["isAIGenerated"] = quiz.questions.contains(where: \.isAIGenerated)
        try await Firestore.firestore().collection("quizzes").document(quiz.id).setData(data)
        if publishNow { try await CreatorQuizStore.publish(quiz.id) }
    }
}
