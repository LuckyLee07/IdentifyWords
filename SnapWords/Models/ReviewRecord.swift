import Foundation

enum ReviewResult: String, Codable {
    case known
    case needsReview
}

struct ReviewRecord: Identifiable, Codable, Hashable {
    let id: String
    let cardId: String
    let reviewedAt: Date
    let result: ReviewResult

    init(cardId: String, result: ReviewResult) {
        self.id = "review_\(UUID().uuidString)"
        self.cardId = cardId
        self.reviewedAt = Date()
        self.result = result
    }
}
