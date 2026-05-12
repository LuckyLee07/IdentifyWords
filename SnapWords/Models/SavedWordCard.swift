import Foundation

enum MasteryStatus: String, Codable, CaseIterable {
    case new
    case learning
    case familiar
    case mastered

    var title: String {
        switch self {
        case .new:
            return "新词"
        case .learning:
            return "学习中"
        case .familiar:
            return "较熟悉"
        case .mastered:
            return "已掌握"
        }
    }
}

struct SavedWordCard: Identifiable, Codable, Hashable {
    var id: String
    var wordId: String
    var word: String
    var translation: String
    var partOfSpeech: String
    var phonetic: String?
    var exampleSentence: String
    var exampleTranslation: String
    var imageLocalPath: String?
    var createdAt: Date
    var reviewCount: Int
    var lastReviewedAt: Date?
    var masteryStatus: MasteryStatus
    var dueAt: Date
    var correctStreak: Int
    var mistakeCount: Int
}

extension SavedWordCard {
    init(word: WordEntry, imageLocalPath: String?) {
        let generatedId = "card_\(UUID().uuidString)"
        let now = Date()
        self.id = generatedId
        self.wordId = word.id
        self.word = word.word
        self.translation = word.translation
        self.partOfSpeech = word.partOfSpeech
        self.phonetic = word.phonetic
        self.exampleSentence = word.exampleSentence
        self.exampleTranslation = word.exampleTranslation
        self.imageLocalPath = imageLocalPath
        self.createdAt = now
        self.reviewCount = 0
        self.lastReviewedAt = nil
        self.masteryStatus = .new
        self.dueAt = now
        self.correctStreak = 0
        self.mistakeCount = 0
    }

    var isDueForReview: Bool {
        dueAt <= Date()
    }

    var reviewDueText: String {
        if isDueForReview {
            return "今日待复习"
        }
        return "下次 \(dueAt.snapWordsRelativeReviewText)"
    }
}

extension SavedWordCard {
    enum CodingKeys: String, CodingKey {
        case id
        case wordId
        case word
        case translation
        case partOfSpeech
        case phonetic
        case exampleSentence
        case exampleTranslation
        case imageLocalPath
        case createdAt
        case reviewCount
        case lastReviewedAt
        case masteryStatus
        case dueAt
        case correctStreak
        case mistakeCount
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        wordId = try container.decode(String.self, forKey: .wordId)
        word = try container.decode(String.self, forKey: .word)
        translation = try container.decode(String.self, forKey: .translation)
        partOfSpeech = try container.decode(String.self, forKey: .partOfSpeech)
        phonetic = try container.decodeIfPresent(String.self, forKey: .phonetic)
        exampleSentence = try container.decode(String.self, forKey: .exampleSentence)
        exampleTranslation = try container.decode(String.self, forKey: .exampleTranslation)
        imageLocalPath = try container.decodeIfPresent(String.self, forKey: .imageLocalPath)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        reviewCount = try container.decode(Int.self, forKey: .reviewCount)
        lastReviewedAt = try container.decodeIfPresent(Date.self, forKey: .lastReviewedAt)
        masteryStatus = try container.decode(MasteryStatus.self, forKey: .masteryStatus)
        dueAt = try container.decodeIfPresent(Date.self, forKey: .dueAt) ?? createdAt
        correctStreak = try container.decodeIfPresent(Int.self, forKey: .correctStreak) ?? 0
        mistakeCount = try container.decodeIfPresent(Int.self, forKey: .mistakeCount) ?? 0
    }
}

enum SaveCardStatus {
    case created
    case alreadyExists
}

struct SaveCardResult {
    let card: SavedWordCard
    let status: SaveCardStatus
}
