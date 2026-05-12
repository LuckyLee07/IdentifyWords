import Foundation

extension Date {
    var snapWordsShortDate: String {
        formatted(date: .abbreviated, time: .omitted)
    }

    var snapWordsRelativeReviewText: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.unitsStyle = .full
        return formatter.localizedString(for: self, relativeTo: Date())
    }
}

extension String {
    var normalizedForLookup: String {
        lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
    }

    var localizedPartOfSpeech: String {
        switch normalizedForLookup {
        case "noun":
            return "名词"
        case "verb":
            return "动词"
        case "adjective":
            return "形容词"
        case "adverb":
            return "副词"
        default:
            return self
        }
    }
}
