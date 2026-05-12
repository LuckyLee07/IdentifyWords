import Foundation

@MainActor
final class VocabularyStore: ObservableObject {
    @Published private(set) var entries: [WordEntry] = []

    init(bundle: Bundle = .main) {
        loadVocabulary(from: bundle)
    }

    func word(id: String) -> WordEntry? {
        entries.first { $0.id == id }
    }

    func word(matching label: String) -> WordEntry? {
        VocabularyMatcher.match(label: label, in: entries)
    }

    private func loadVocabulary(from bundle: Bundle) {
        guard let url = bundle.url(forResource: "vocabulary", withExtension: "json") else {
            entries = Self.fallbackEntries
            return
        }

        do {
            let data = try Data(contentsOf: url)
            entries = try JSONDecoder().decode([WordEntry].self, from: data)
        } catch {
            entries = Self.fallbackEntries
        }
    }

    private static let fallbackEntries: [WordEntry] = [
        WordEntry(
            id: "word_cup",
            word: "cup",
            translation: "杯子",
            partOfSpeech: "noun",
            phonetic: "/kʌp/",
            category: "home",
            level: "beginner",
            exampleSentence: "This is a cup.",
            exampleTranslation: "这是一只杯子。",
            aliases: ["mug", "teacup"],
            modelLabels: ["cup", "coffee mug", "mug"]
        ),
        WordEntry(
            id: "word_book",
            word: "book",
            translation: "书",
            partOfSpeech: "noun",
            phonetic: "/bʊk/",
            category: "school",
            level: "beginner",
            exampleSentence: "This is a book.",
            exampleTranslation: "这是一本书。",
            aliases: ["textbook"],
            modelLabels: ["book", "textbook"]
        )
    ]
}

enum VocabularyMatcher {
    static func match(label: String, in vocabulary: [WordEntry]) -> WordEntry? {
        let normalizedLabels = label.normalizedLabelCandidates
        var bestMatch: (entry: WordEntry, score: Int)?

        for entry in vocabulary {
            let score = max(
                matchScore(for: entry.word, in: normalizedLabels),
                entry.aliases.map { matchScore(for: $0, in: normalizedLabels) }.max() ?? 0,
                entry.modelLabels.map { matchScore(for: $0, in: normalizedLabels) }.max() ?? 0
            )

            guard score > 0 else {
                continue
            }

            if bestMatch == nil || score > bestMatch!.score {
                bestMatch = (entry: entry, score: score)
            }
        }

        return bestMatch?.entry
    }

    static func results(from labels: [(label: String, confidence: Double)], vocabulary: [WordEntry], limit: Int = 8) -> [RecognitionResult] {
        let recognizedLabels = labels.map {
            RecognizedLabel(label: $0.label, confidence: $0.confidence, source: .classification)
        }
        return results(from: recognizedLabels, vocabulary: vocabulary, limit: limit)
    }

    static func results(from labels: [RecognizedLabel], vocabulary: [WordEntry], limit: Int = 8) -> [RecognitionResult] {
        var buckets: [String: RecognitionBucket] = [:]

        for label in labels {
            let word = match(label: label.label, in: vocabulary)
            let key = word?.id ?? label.label.normalizedForLookup
            guard !key.isEmpty else {
                continue
            }

            var bucket = buckets[key] ?? RecognitionBucket(matchedWord: word)
            bucket.matchedWord = bucket.matchedWord ?? word
            bucket.evidence.append(label)
            buckets[key] = bucket
        }

        let results = buckets.values.map { bucket in
            bucket.result()
        }

        let matchedResults = results
            .filter { $0.matchedWord != nil }
            .sorted { $0.score > $1.score }
        let unmatchedResults = results
            .filter { $0.matchedWord == nil }
            .sorted { $0.score > $1.score }

        return Array((matchedResults + unmatchedResults).prefix(limit))
    }

    private static func matchScore(for term: String, in labels: Set<String>) -> Int {
        let normalizedTerm = term.normalizedForLookup
        guard !normalizedTerm.isEmpty else {
            return 0
        }

        if labels.contains(normalizedTerm) {
            return 2
        }

        guard normalizedTerm.count >= 4 else {
            return 0
        }

        return labels.contains { label in
            label.containsWholeWord(normalizedTerm)
        } ? 1 : 0
    }
}

private struct RecognitionBucket {
    var matchedWord: WordEntry?
    var evidence: [RecognizedLabel] = []

    func result() -> RecognitionResult {
        let sortedEvidence = evidence.sorted {
            if $0.weightedScore == $1.weightedScore {
                return $0.source.sortOrder < $1.source.sortOrder
            }
            return $0.weightedScore > $1.weightedScore
        }
        let best = sortedEvidence.first
        let sourceCount = Set(evidence.map(\.source)).count
        let sourceBonus = min(Double(max(sourceCount - 1, 0)) * 0.04, 0.1)
        let evidenceBonus = min(Double(max(evidence.count - 1, 0)) * 0.01, 0.05)
        let score = min((best?.weightedScore ?? 0) + sourceBonus + evidenceBonus, 1)

        return RecognitionResult(
            label: best?.label ?? matchedWord?.word ?? "",
            confidence: best?.normalizedConfidence ?? 0,
            matchedWord: matchedWord,
            score: score,
            evidence: sortedEvidence
        )
    }
}

private extension String {
    var normalizedLabelCandidates: Set<String> {
        var candidates = Set<String>()
        let separators = CharacterSet(charactersIn: ",;/|")
        let parts = components(separatedBy: separators)

        candidates.insert(normalizedForLookup)
        parts
            .map { $0.normalizedForLookup }
            .filter { !$0.isEmpty }
            .forEach { candidates.insert($0) }

        return candidates
    }

    func containsWholeWord(_ word: String) -> Bool {
        let tokens = split(separator: " ").map(String.init)
        return tokens.contains(word)
    }
}
