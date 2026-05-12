import UIKit

@MainActor
final class AppViewModel: ObservableObject {
    @Published var selectedImage: UIImage?
    @Published var recognitionResults: [RecognitionResult] = []
    @Published var isRecognizing = false
    @Published var recognitionMessage: String?

    let vocabularyStore: VocabularyStore
    let savedCardStore: SavedCardStore
    let recognitionFeedbackStore: RecognitionFeedbackStore
    let personalMemoryStore: PersonalMemoryStore
    let speechService: SpeechService

    private let recognitionService: ImageRecognitionServicing
    private let semanticService: MobileCLIPSemanticService

    init() {
        let semanticService = MobileCLIPSemanticService()
        self.vocabularyStore = VocabularyStore()
        self.savedCardStore = SavedCardStore()
        self.recognitionFeedbackStore = RecognitionFeedbackStore()
        self.personalMemoryStore = PersonalMemoryStore()
        self.speechService = SpeechService()
        self.semanticService = semanticService
        self.recognitionService = VisionCoreMLRecognitionService(semanticService: semanticService)
    }

    init(
        vocabularyStore: VocabularyStore,
        savedCardStore: SavedCardStore,
        recognitionFeedbackStore: RecognitionFeedbackStore,
        personalMemoryStore: PersonalMemoryStore,
        speechService: SpeechService,
        semanticService: MobileCLIPSemanticService,
        recognitionService: ImageRecognitionServicing
    ) {
        self.vocabularyStore = vocabularyStore
        self.savedCardStore = savedCardStore
        self.recognitionFeedbackStore = recognitionFeedbackStore
        self.personalMemoryStore = personalMemoryStore
        self.speechService = speechService
        self.semanticService = semanticService
        self.recognitionService = recognitionService
    }

    func prepareImage(_ image: UIImage) {
        selectedImage = image.normalizedForRecognition()
        recognitionResults = []
        recognitionMessage = nil
        Task {
            await recognizeSelectedImage()
        }
    }

    func recognizeSelectedImage() async {
        guard let selectedImage else {
            recognitionMessage = "请先选择一张照片。"
            return
        }

        isRecognizing = true
        recognitionMessage = "正在识别照片里的物品..."

        do {
            let baseResults = try await recognitionService.recognize(image: selectedImage, vocabulary: vocabularyStore.entries)
            let results = await resultsByApplyingPersonalMemory(to: baseResults, image: selectedImage)
            recognitionResults = results
            recognitionMessage = message(for: results, isMemoryFallback: false)
        } catch {
            let memoryLabels = await personalMemoryLabels(for: selectedImage, baseResults: [])
            let memoryResults = VocabularyMatcher.results(
                from: memoryLabels,
                vocabulary: vocabularyStore.entries,
                limit: 10
            )

            if memoryResults.isEmpty {
                recognitionResults = []
                recognitionMessage = "暂时无法识别这张图片。请让要学习的物品更清晰、少遮挡。"
            } else {
                recognitionResults = memoryResults
                recognitionMessage = message(for: memoryResults, isMemoryFallback: true)
            }
        }

        isRecognizing = false
    }

    func saveCard(for word: WordEntry) -> SaveCardResult {
        savedCardStore.save(word: word, image: selectedImage)
    }

    func recognitionResult(for word: WordEntry) -> RecognitionResult? {
        recognitionResults
            .filter { $0.matchedWord?.id == word.id }
            .sorted { $0.normalizedScore > $1.normalizedScore }
            .first
    }

    @discardableResult
    func confirmRecognition(for word: WordEntry) -> RecognitionFeedbackRecord? {
        guard let result = recognitionResult(for: word) else {
            return nil
        }

        let record = recognitionFeedbackStore.record(
            predictedResult: result,
            correctedWord: word,
            outcome: .confirmed
        )
        if let selectedImage {
            Task {
                await savePersonalMemory(feedback: record, result: result, image: selectedImage)
            }
        }
        return record
    }

    @discardableResult
    func correctRecognition(
        predictedWord: WordEntry,
        correctedWord: WordEntry
    ) -> RecognitionFeedbackRecord? {
        guard let result = recognitionResult(for: predictedWord) else {
            return nil
        }

        let record = recognitionFeedbackStore.record(
            predictedResult: result,
            correctedWord: correctedWord,
            outcome: .corrected
        )
        if let selectedImage {
            Task {
                await savePersonalMemory(feedback: record, result: result, image: selectedImage)
            }
        }
        return record
    }

    private func resultsByApplyingPersonalMemory(
        to baseResults: [RecognitionResult],
        image: UIImage
    ) async -> [RecognitionResult] {
        let memoryLabels = await personalMemoryLabels(for: image, baseResults: baseResults)
        guard !memoryLabels.isEmpty else {
            return baseResults
        }

        let labels = baseResults.flatMap(\.evidence) + memoryLabels
        let results = VocabularyMatcher.results(
            from: labels,
            vocabulary: vocabularyStore.entries,
            limit: 10
        )
        return results.isEmpty ? baseResults : results
    }

    private func personalMemoryLabels(
        for image: UIImage,
        baseResults: [RecognitionResult]
    ) async -> [RecognizedLabel] {
        guard !personalMemoryStore.records.isEmpty else {
            return []
        }

        var probes: [PersonalMemoryProbe] = []
        if let embedding = await semanticService.imageEmbedding(for: image) {
            probes.append(PersonalMemoryProbe(embedding: embedding, region: nil))
        }

        for region in personalMemoryRegions(from: baseResults) {
            guard
                let cropImage = image.croppedForPersonalMemory(visionBoundingBox: region.visionBoundingBox),
                let embedding = await semanticService.imageEmbedding(for: cropImage)
            else {
                continue
            }
            probes.append(PersonalMemoryProbe(embedding: embedding, region: region))
        }

        return personalMemoryStore.labels(for: probes, vocabulary: vocabularyStore.entries)
    }

    private func personalMemoryRegions(from results: [RecognitionResult]) -> [RecognitionRegion] {
        var regions: [RecognitionRegion] = []

        for result in results.sorted(by: { $0.normalizedScore > $1.normalizedScore }) {
            guard let region = result.region else {
                continue
            }

            if regions.contains(where: { intersectionOverUnion($0.visionBoundingBox, region.visionBoundingBox) > 0.72 }) {
                continue
            }

            regions.append(region)
            if regions.count >= 5 {
                break
            }
        }

        return regions
    }

    private func savePersonalMemory(
        feedback: RecognitionFeedbackRecord,
        result: RecognitionResult,
        image: UIImage
    ) async {
        let memoryImage: UIImage
        if
            let region = result.region,
            let cropImage = image.croppedForPersonalMemory(visionBoundingBox: region.visionBoundingBox)
        {
            memoryImage = cropImage
        } else {
            memoryImage = image
        }

        guard let embedding = await semanticService.imageEmbedding(for: memoryImage) else {
            return
        }
        personalMemoryStore.record(feedback: feedback, embedding: embedding)
    }

    private func message(for results: [RecognitionResult], isMemoryFallback: Bool) -> String? {
        if isMemoryFallback {
            return "已根据本地记忆找到候选，请确认是否正确。"
        }

        if !results.contains(where: { $0.matchedWord != nil }) {
            return "识别到一些候选，但词库里暂时没有合适单词。可以手动选择。"
        }

        if results.first?.normalizedScore ?? 0 < 0.45 {
            return "识别结果可能不够准确，请选择最接近的单词。"
        }

        if results.first?.evidence.contains(where: { $0.source == .personalMemory }) == true {
            return "本地记忆已参与这次识别，请确认结果是否正确。"
        }

        return nil
    }
}

private extension UIImage {
    func normalizedForRecognition() -> UIImage {
        guard imageOrientation != .up else {
            return self
        }

        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }

    func croppedForPersonalMemory(visionBoundingBox box: CGRect) -> UIImage? {
        guard let cgImage else {
            return nil
        }

        let imageBounds = CGRect(
            x: 0,
            y: 0,
            width: CGFloat(cgImage.width),
            height: CGFloat(cgImage.height)
        )
        let pixelRect = CGRect(
            x: box.minX * imageBounds.width,
            y: (1 - box.maxY) * imageBounds.height,
            width: box.width * imageBounds.width,
            height: box.height * imageBounds.height
        )
        .integral
        .intersection(imageBounds)

        guard
            !pixelRect.isNull,
            pixelRect.width >= 8,
            pixelRect.height >= 8,
            let croppedImage = cgImage.cropping(to: pixelRect)
        else {
            return nil
        }

        return UIImage(cgImage: croppedImage, scale: scale, orientation: .up)
    }
}

private func intersectionOverUnion(_ lhs: CGRect, _ rhs: CGRect) -> CGFloat {
    let intersection = lhs.intersection(rhs)
    guard !intersection.isNull else {
        return 0
    }

    let intersectionArea = intersection.width * intersection.height
    let unionArea = lhs.width * lhs.height + rhs.width * rhs.height - intersectionArea
    guard unionArea > 0 else {
        return 0
    }
    return intersectionArea / unionArea
}
