import Foundation
import UIKit

@MainActor
final class SavedCardStore: ObservableObject {
    @Published private(set) var cards: [SavedWordCard] = []
    @Published private(set) var reviewRecords: [ReviewRecord] = []

    private let fileManager: FileManager
    private let appFolderURL: URL
    private let cardsURL: URL
    private let reviewsURL: URL
    private let imagesFolderURL: URL

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager

        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        self.appFolderURL = baseURL.appendingPathComponent("SnapWords", isDirectory: true)
        self.cardsURL = appFolderURL.appendingPathComponent("saved_cards.json")
        self.reviewsURL = appFolderURL.appendingPathComponent("review_records.json")
        self.imagesFolderURL = appFolderURL.appendingPathComponent("Images", isDirectory: true)

        createFoldersIfNeeded()
        load()
    }

    func card(id: String) -> SavedWordCard? {
        cards.first { $0.id == id }
    }

    var dueReviewCount: Int {
        reviewQueue(includeFutureCards: false).count
    }

    var nextDueCard: SavedWordCard? {
        let now = Date()
        return cards
            .filter { $0.dueAt > now }
            .sorted { $0.dueAt < $1.dueAt }
            .first
    }

    func reviewQueue(includeFutureCards: Bool) -> [SavedWordCard] {
        let now = Date()
        let eligibleCards = includeFutureCards ? cards : cards.filter { $0.dueAt <= now }
        return eligibleCards.sorted { first, second in
            let firstIsDue = first.dueAt <= now
            let secondIsDue = second.dueAt <= now

            if firstIsDue != secondIsDue {
                return firstIsDue && !secondIsDue
            }
            if first.dueAt != second.dueAt {
                return first.dueAt < second.dueAt
            }
            if first.mistakeCount != second.mistakeCount {
                return first.mistakeCount > second.mistakeCount
            }
            return first.createdAt > second.createdAt
        }
    }

    func save(word: WordEntry, image: UIImage?) -> SaveCardResult {
        if let existingCard = cards.first(where: { $0.wordId == word.id }) {
            return SaveCardResult(card: existingCard, status: .alreadyExists)
        }

        let id = "card_\(UUID().uuidString)"
        let imagePath = saveImage(image, id: id)
        var card = SavedWordCard(word: word, imageLocalPath: imagePath)
        card.id = id
        cards.insert(card, at: 0)
        persistCards()
        return SaveCardResult(card: card, status: .created)
    }

    func delete(_ card: SavedWordCard) {
        if let imageURL = imageURL(for: card) {
            try? fileManager.removeItem(at: imageURL)
        }
        cards.removeAll { $0.id == card.id }
        reviewRecords.removeAll { $0.cardId == card.id }
        persistCards()
        persistReviews()
    }

    func markReview(card: SavedWordCard, result: ReviewResult) {
        guard let index = cards.firstIndex(where: { $0.id == card.id }) else {
            return
        }

        let now = Date()
        cards[index].reviewCount += 1
        cards[index].lastReviewedAt = now

        switch result {
        case .needsReview:
            cards[index].correctStreak = 0
            cards[index].mistakeCount += 1
            cards[index].masteryStatus = .learning
        case .known:
            cards[index].correctStreak += 1
            cards[index].masteryStatus = updatedStatus(correctStreak: cards[index].correctStreak)
        }
        cards[index].dueAt = nextDueDate(result: result, correctStreak: cards[index].correctStreak, from: now)

        reviewRecords.insert(ReviewRecord(cardId: card.id, result: result), at: 0)
        persistCards()
        persistReviews()
    }

    func clearAll() {
        try? fileManager.removeItem(at: appFolderURL)
        cards = []
        reviewRecords = []
        createFoldersIfNeeded()
    }

    func imageURL(for card: SavedWordCard) -> URL? {
        guard let imageLocalPath = card.imageLocalPath else {
            return nil
        }
        return appFolderURL.appendingPathComponent(imageLocalPath)
    }

    private func createFoldersIfNeeded() {
        try? fileManager.createDirectory(at: imagesFolderURL, withIntermediateDirectories: true)
    }

    private func load() {
        cards = decode([SavedWordCard].self, from: cardsURL)
            .sorted { $0.createdAt > $1.createdAt }
        reviewRecords = decode([ReviewRecord].self, from: reviewsURL)
            .sorted { $0.reviewedAt > $1.reviewedAt }
    }

    private func persistCards() {
        cards.sort { $0.createdAt > $1.createdAt }
        encode(cards, to: cardsURL)
    }

    private func persistReviews() {
        reviewRecords.sort { $0.reviewedAt > $1.reviewedAt }
        encode(reviewRecords, to: reviewsURL)
    }

    private func saveImage(_ image: UIImage?, id: String) -> String? {
        guard let data = image?.jpegData(compressionQuality: 0.82) else {
            return nil
        }

        let fileName = "\(id).jpg"
        let url = imagesFolderURL.appendingPathComponent(fileName)

        do {
            try data.write(to: url, options: .atomic)
            return "Images/\(fileName)"
        } catch {
            return nil
        }
    }

    private func updatedStatus(correctStreak: Int) -> MasteryStatus {
        if correctStreak >= 4 {
            return .mastered
        }
        if correctStreak >= 2 {
            return .familiar
        }
        return .learning
    }

    private func nextDueDate(result: ReviewResult, correctStreak: Int, from date: Date) -> Date {
        switch result {
        case .needsReview:
            return date.addingTimeInterval(10 * 60)
        case .known:
            let intervalByStreak: [TimeInterval] = [
                24 * 60 * 60,
                3 * 24 * 60 * 60,
                7 * 24 * 60 * 60,
                14 * 24 * 60 * 60,
                30 * 24 * 60 * 60
            ]
            let interval = intervalByStreak[min(max(correctStreak - 1, 0), intervalByStreak.count - 1)]
            return date.addingTimeInterval(interval)
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from url: URL) -> T {
        guard let data = try? Data(contentsOf: url) else {
            return emptyValue(for: type)
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(type, from: data)
        } catch {
            return emptyValue(for: type)
        }
    }

    private func encode<T: Encodable>(_ value: T, to url: URL) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            assertionFailure("Failed to persist local data: \(error.localizedDescription)")
        }
    }

    private func emptyValue<T>(for type: T.Type) -> T {
        if type == [SavedWordCard].self {
            return [] as! T
        }
        if type == [ReviewRecord].self {
            return [] as! T
        }
        fatalError("Unsupported empty local storage type.")
    }
}
