import Foundation
import FirebaseFirestore

protocol PolyQuizSubmitting {
    func submit(_ quiz: Quiz) async throws
}

/// Saves a quiz in Firestore `quizzes`. It starts as Pending until an admin approves it.
final class FirestoreQuizSubmissionService: PolyQuizSubmitting {
    func submit(_ quiz: Quiz) async throws {
        var data = try Firestore.Encoder().encode(quiz)
        // The security rules check the owner under this name.
        data["creatorID"] = quiz.creatorId
        try await Firestore.firestore().collection("quizzes").document(quiz.id).setData(data)
    }
}
