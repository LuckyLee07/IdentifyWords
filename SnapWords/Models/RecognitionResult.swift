import CoreGraphics
import Foundation

enum RecognitionSource: String, CaseIterable, Codable, Hashable {
    case objectDetection
    case semanticCrop
    case classification
    case semantic
    case personalMemory
    case mock

    var displayName: String {
        switch self {
        case .objectDetection:
            return "YOLO"
        case .semanticCrop:
            return "MobileCLIP裁剪"
        case .classification:
            return "MobileNet"
        case .semantic:
            return "MobileCLIP"
        case .personalMemory:
            return "本地记忆"
        case .mock:
            return "Mock"
        }
    }

    var weight: Double {
        switch self {
        case .objectDetection:
            return 1.18
        case .semanticCrop:
            return 1.15
        case .semantic:
            return 1.08
        case .personalMemory:
            return 1.06
        case .classification:
            return 0.84
        case .mock:
            return 1.0
        }
    }

    var sortOrder: Int {
        switch self {
        case .objectDetection:
            return 0
        case .semanticCrop:
            return 1
        case .semantic:
            return 2
        case .classification:
            return 3
        case .personalMemory:
            return 4
        case .mock:
            return 5
        }
    }
}

struct RecognizedLabel: Hashable {
    let label: String
    let confidence: Double
    let source: RecognitionSource
    let region: RecognitionRegion?

    init(
        label: String,
        confidence: Double,
        source: RecognitionSource
    ) {
        self.init(label: label, confidence: confidence, source: source, region: nil)
    }

    init(
        label: String,
        confidence: Double,
        source: RecognitionSource,
        region: RecognitionRegion?
    ) {
        self.label = label
        self.confidence = confidence
        self.source = source
        self.region = region
    }

    var normalizedConfidence: Double {
        min(max(confidence, 0), 1)
    }

    var weightedScore: Double {
        min(normalizedConfidence * source.weight, 1)
    }
}

struct RecognitionResult: Identifiable, Hashable {
    let label: String
    let confidence: Double
    let matchedWord: WordEntry?
    let score: Double
    let evidence: [RecognizedLabel]

    init(
        label: String,
        confidence: Double,
        matchedWord: WordEntry?,
        score: Double? = nil,
        evidence: [RecognizedLabel] = []
    ) {
        self.label = label
        self.confidence = confidence
        self.matchedWord = matchedWord
        self.evidence = evidence.isEmpty
            ? [RecognizedLabel(label: label, confidence: confidence, source: .classification)]
            : evidence
        self.score = score ?? self.evidence.map(\.weightedScore).max() ?? min(max(confidence, 0), 1)
    }

    var id: String {
        matchedWord?.id ?? label.normalizedForLookup
    }

    var displayWord: String {
        matchedWord?.word ?? label
    }

    var displayTranslation: String {
        matchedWord?.translation ?? "词库中暂无匹配"
    }

    var normalizedConfidence: Double {
        min(max(confidence, 0), 1)
    }

    var normalizedScore: Double {
        min(max(score, 0), 1)
    }

    var region: RecognitionRegion? {
        evidence.first { $0.region != nil }?.region
    }

    var primarySource: RecognitionSource {
        evidence.sorted {
            if $0.weightedScore == $1.weightedScore {
                return $0.source.sortOrder < $1.source.sortOrder
            }
            return $0.weightedScore > $1.weightedScore
        }.first?.source ?? .classification
    }

    var sourceSummary: String {
        let sources = evidence
            .map(\.source)
            .uniqued()
            .sorted { $0.sortOrder < $1.sortOrder }
            .map(\.displayName)
        return sources.joined(separator: " + ")
    }

    var confidenceText: String {
        if normalizedScore >= 0.75 {
            return "较高"
        }
        if normalizedScore >= 0.45 {
            return "中等"
        }
        return "较低"
    }
}

struct RecognitionRegion: Codable, Hashable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    init(x: Double, y: Double, width: Double, height: Double) {
        self.x = min(max(x, 0), 1)
        self.y = min(max(y, 0), 1)
        self.width = min(max(width, 0), 1 - self.x)
        self.height = min(max(height, 0), 1 - self.y)
    }

    init(visionBoundingBox: CGRect) {
        self.init(
            x: visionBoundingBox.minX,
            y: visionBoundingBox.minY,
            width: visionBoundingBox.width,
            height: visionBoundingBox.height
        )
    }

    var visionBoundingBox: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
