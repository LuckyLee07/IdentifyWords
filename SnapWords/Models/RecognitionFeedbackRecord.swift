import Foundation

enum RecognitionFeedbackOutcome: String, Codable, Hashable {
    case confirmed
    case corrected
}

struct RecognitionFeedbackEvidence: Codable, Hashable {
    let label: String
    let confidence: Double
    let source: RecognitionSource
    let weightedScore: Double
}

struct RecognitionFeedbackRecord: Identifiable, Codable, Hashable {
    let id: String
    let createdAt: Date
    let outcome: RecognitionFeedbackOutcome
    let predictedWordId: String?
    let predictedWord: String
    let predictedTranslation: String?
    let correctedWordId: String
    let correctedWord: String
    let correctedTranslation: String
    let score: Double
    let region: RecognitionRegion?
    let sourceSummary: String
    let evidence: [RecognitionFeedbackEvidence]
}

extension RecognitionFeedbackRecord {
    init(
        predictedResult: RecognitionResult,
        correctedWord: WordEntry,
        outcome: RecognitionFeedbackOutcome
    ) {
        self.id = "feedback_\(UUID().uuidString)"
        self.createdAt = Date()
        self.outcome = outcome
        self.predictedWordId = predictedResult.matchedWord?.id
        self.predictedWord = predictedResult.displayWord
        self.predictedTranslation = predictedResult.matchedWord?.translation
        self.correctedWordId = correctedWord.id
        self.correctedWord = correctedWord.word
        self.correctedTranslation = correctedWord.translation
        self.score = predictedResult.normalizedScore
        self.region = predictedResult.region
        self.sourceSummary = predictedResult.sourceSummary
        self.evidence = predictedResult.evidence.map {
            RecognitionFeedbackEvidence(
                label: $0.label,
                confidence: $0.normalizedConfidence,
                source: $0.source,
                weightedScore: $0.weightedScore
            )
        }
    }
}
