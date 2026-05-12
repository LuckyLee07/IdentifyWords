import Foundation

struct WordEntry: Identifiable, Codable, Hashable {
    let id: String
    let word: String
    let translation: String
    let partOfSpeech: String
    let phonetic: String?
    let category: String
    let level: String
    let exampleSentence: String
    let exampleTranslation: String
    let aliases: [String]
    let modelLabels: [String]
}

extension WordEntry {
    var displayPartOfSpeech: String {
        partOfSpeech.localizedPartOfSpeech
    }
}
