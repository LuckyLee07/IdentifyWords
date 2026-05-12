import Foundation

@MainActor
final class RecognitionFeedbackStore: ObservableObject {
    @Published private(set) var records: [RecognitionFeedbackRecord] = []

    private let fileManager: FileManager
    private let appFolderURL: URL
    private let feedbackURL: URL

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager

        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        self.appFolderURL = baseURL.appendingPathComponent("SnapWords", isDirectory: true)
        self.feedbackURL = appFolderURL.appendingPathComponent("recognition_feedback.json")

        createFolderIfNeeded()
        load()
    }

    @discardableResult
    func record(
        predictedResult: RecognitionResult,
        correctedWord: WordEntry,
        outcome: RecognitionFeedbackOutcome
    ) -> RecognitionFeedbackRecord {
        let record = RecognitionFeedbackRecord(
            predictedResult: predictedResult,
            correctedWord: correctedWord,
            outcome: outcome
        )
        records.insert(record, at: 0)
        persist()
        return record
    }

    func clearAll() {
        records = []
        persist()
    }

    private func createFolderIfNeeded() {
        try? fileManager.createDirectory(at: appFolderURL, withIntermediateDirectories: true)
    }

    private func load() {
        guard let data = try? Data(contentsOf: feedbackURL) else {
            records = []
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            records = try decoder.decode([RecognitionFeedbackRecord].self, from: data)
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
            try data.write(to: feedbackURL, options: .atomic)
        } catch {
            assertionFailure("Failed to persist recognition feedback: \(error.localizedDescription)")
        }
    }
}
