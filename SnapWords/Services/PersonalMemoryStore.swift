import Foundation

struct PersonalMemoryProbe {
    let embedding: [Float]
    let region: RecognitionRegion?
}

@MainActor
final class PersonalMemoryStore: ObservableObject {
    @Published private(set) var records: [PersonalMemoryRecord] = []

    private let fileManager: FileManager
    private let appFolderURL: URL
    private let memoryURL: URL

    private static let minimumSimilarity: Float = 0.82
    private static let maxRecordsPerWord = 18
    private static let maxTotalRecords = 600

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager

        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        self.appFolderURL = baseURL.appendingPathComponent("SnapWords", isDirectory: true)
        self.memoryURL = appFolderURL.appendingPathComponent("personal_memory.json")

        createFolderIfNeeded()
        load()
    }

    @discardableResult
    func record(
        feedback: RecognitionFeedbackRecord,
        embedding: [Float]
    ) -> PersonalMemoryRecord? {
        let normalizedEmbedding = Self.normalized(embedding)
        guard !normalizedEmbedding.isEmpty else {
            return nil
        }

        let record = PersonalMemoryRecord(feedback: feedback, embedding: normalizedEmbedding)
        records.insert(record, at: 0)
        pruneRecords()
        persist()
        return record
    }

    func labels(
        for probes: [PersonalMemoryProbe],
        vocabulary: [WordEntry],
        limit: Int = 5
    ) -> [RecognizedLabel] {
        guard !records.isEmpty, !probes.isEmpty else {
            return []
        }

        let wordsByID = Dictionary(uniqueKeysWithValues: vocabulary.map { ($0.id, $0) })
        var bestMatches: [String: PersonalMemoryMatch] = [:]

        for record in records {
            guard let word = wordsByID[record.wordId] else {
                continue
            }

            for probe in probes where record.embedding.count == probe.embedding.count {
                let similarity = Self.dot(record.embedding, probe.embedding)
                guard similarity >= Self.minimumSimilarity else {
                    continue
                }

                let existing = bestMatches[word.id]
                if existing == nil || similarity > existing!.similarity {
                    bestMatches[word.id] = PersonalMemoryMatch(
                        word: word,
                        similarity: similarity,
                        region: probe.region
                    )
                }
            }
        }

        return bestMatches.values
            .sorted { $0.similarity > $1.similarity }
            .prefix(limit)
            .map { match in
                RecognizedLabel(
                    label: match.word.word,
                    confidence: Self.confidence(for: match.similarity),
                    source: .personalMemory,
                    region: match.region
                )
            }
    }

    func clearAll() {
        records = []
        persist()
    }

    private func createFolderIfNeeded() {
        try? fileManager.createDirectory(at: appFolderURL, withIntermediateDirectories: true)
    }

    private func load() {
        guard let data = try? Data(contentsOf: memoryURL) else {
            records = []
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            records = try decoder.decode([PersonalMemoryRecord].self, from: data)
                .sorted { $0.createdAt > $1.createdAt }
        } catch {
            records = []
        }
    }

    private func persist() {
        do {
            records.sort { $0.createdAt > $1.createdAt }
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(records)
            try data.write(to: memoryURL, options: .atomic)
        } catch {
            assertionFailure("Failed to persist personal memory: \(error.localizedDescription)")
        }
    }

    private func pruneRecords() {
        let sortedRecords = records.sorted { $0.createdAt > $1.createdAt }
        var countsByWordID: [String: Int] = [:]
        var keptRecords: [PersonalMemoryRecord] = []
        keptRecords.reserveCapacity(min(sortedRecords.count, Self.maxTotalRecords))

        for record in sortedRecords {
            guard keptRecords.count < Self.maxTotalRecords else {
                break
            }

            let count = countsByWordID[record.wordId, default: 0]
            guard count < Self.maxRecordsPerWord else {
                continue
            }

            keptRecords.append(record)
            countsByWordID[record.wordId] = count + 1
        }

        records = keptRecords
    }

    private static func confidence(for similarity: Float) -> Double {
        let span = max(1 - minimumSimilarity, 0.001)
        let closeness = min(max((similarity - minimumSimilarity) / span, 0), 1)
        return min(0.98, 0.78 + Double(closeness) * 0.2)
    }

    private static func normalized(_ vector: [Float]) -> [Float] {
        let norm = sqrt(vector.reduce(Float(0)) { $0 + $1 * $1 })
        guard norm > 0 else {
            return vector
        }
        return vector.map { $0 / norm }
    }

    private static func dot(_ lhs: [Float], _ rhs: [Float]) -> Float {
        zip(lhs, rhs).reduce(Float(0)) { $0 + $1.0 * $1.1 }
    }
}

private struct PersonalMemoryMatch {
    let word: WordEntry
    let similarity: Float
    let region: RecognitionRegion?
}
