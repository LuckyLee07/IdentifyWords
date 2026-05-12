import Foundation

struct PersonalMemoryRecord: Identifiable, Codable, Hashable {
    let id: String
    let createdAt: Date
    let wordId: String
    let word: String
    let outcome: RecognitionFeedbackOutcome
    let region: RecognitionRegion?
    let feedbackId: String
    let sourceScore: Double
    let embedding: [Float]
}

extension PersonalMemoryRecord {
    init(feedback: RecognitionFeedbackRecord, embedding: [Float]) {
        self.id = "memory_\(UUID().uuidString)"
        self.createdAt = Date()
        self.wordId = feedback.correctedWordId
        self.word = feedback.correctedWord
        self.outcome = feedback.outcome
        self.region = feedback.region
        self.feedbackId = feedback.id
        self.sourceScore = feedback.score
        self.embedding = embedding
    }
}
