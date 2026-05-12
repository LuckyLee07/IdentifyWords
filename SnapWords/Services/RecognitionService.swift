import CoreML
import UIKit
@preconcurrency import Vision

enum RecognitionError: LocalizedError {
    case invalidImage
    case noResults

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "无法读取所选图片。"
        case .noResults:
            return "没有找到可用的识别结果。"
        }
    }
}

protocol ImageRecognitionServicing {
    func recognize(image: UIImage, vocabulary: [WordEntry]) async throws -> [RecognitionResult]
}

final class MockImageRecognitionService: ImageRecognitionServicing {
    func recognize(image: UIImage, vocabulary: [WordEntry]) async throws -> [RecognitionResult] {
        try await Task.sleep(nanoseconds: 450_000_000)

        let labels: [(label: String, confidence: Double)] = [
            ("cup", 0.86),
            ("bottle", 0.68),
            ("book", 0.54),
            ("chair", 0.41),
            ("apple", 0.33)
        ]

        let results = VocabularyMatcher.results(
            from: labels.map { RecognizedLabel(label: $0.label, confidence: $0.confidence, source: .mock) },
            vocabulary: vocabulary
        )
        if results.isEmpty {
            throw RecognitionError.noResults
        }
        return results
    }
}

final class VisionCoreMLRecognitionService: ImageRecognitionServicing {
    private let modelResourceName: String
    private let classificationFallbackModelResourceName: String
    private let bundle: Bundle
    private let fallback: ImageRecognitionServicing
    private let semanticService: MobileCLIPSemanticService
    private let minimumConfidence: Double
    private let modelLock = NSLock()
    private let classificationModelLock = NSLock()
    private var modelLoadResult: Result<VNCoreMLModel?, Error>?
    private var classificationModelLoadResult: Result<VNCoreMLModel?, Error>?

    init(
        modelResourceName: String = "YOLOv3TinyInt8LUT",
        classificationFallbackModelResourceName: String = "MobileNetV2Int8LUT",
        bundle: Bundle = .main,
        fallback: ImageRecognitionServicing = MockImageRecognitionService(),
        semanticService: MobileCLIPSemanticService = MobileCLIPSemanticService(),
        minimumConfidence: Double = 0.18
    ) {
        self.modelResourceName = modelResourceName
        self.classificationFallbackModelResourceName = classificationFallbackModelResourceName
        self.bundle = bundle
        self.fallback = fallback
        self.semanticService = semanticService
        self.minimumConfidence = minimumConfidence
    }

    func recognize(image: UIImage, vocabulary: [WordEntry]) async throws -> [RecognitionResult] {
        let recognitionImage = image.normalizedForRecognition()
        guard let cgImage = recognitionImage.cgImage else {
            throw RecognitionError.invalidImage
        }

        let detectionModel = try? loadDetectionModel()
        let classificationModel = try? loadClassificationFallbackModel()

        guard detectionModel != nil || classificationModel != nil else {
            return try await fallback.recognize(image: image, vocabulary: vocabulary)
        }

        var labels: [RecognizedLabel] = []
        var objectCropCandidates: [ObjectCropCandidate] = []
        if let detectionModel {
            if let detectionPass = try? await detectedObjects(in: recognitionImage, cgImage: cgImage, visionModel: detectionModel) {
                labels += detectionPass.labels
                objectCropCandidates = detectionPass.cropCandidates
            }
        }
        if let classificationModel {
            labels += (try? await classifiedLabels(in: recognitionImage, cgImage: cgImage, visionModel: classificationModel)) ?? []
        }
        labels += await semanticService.labels(image: recognitionImage, vocabulary: vocabulary)

        let crops = Self.semanticCrops(from: objectCropCandidates, image: recognitionImage)
        for crop in crops {
            labels += await semanticService.labels(
                image: crop.image,
                vocabulary: vocabulary,
                limit: 5,
                source: .semanticCrop,
                region: crop.region
            )
        }

        let mergedLabels = Self.mergedLabels(from: labels, limit: 24)
        #if DEBUG
        Self.log(labels: mergedLabels)
        #endif

        let results = VocabularyMatcher.results(from: mergedLabels, vocabulary: vocabulary, limit: 10)

        if results.isEmpty {
            throw RecognitionError.noResults
        }
        return results
    }

    private func detectedObjects(in image: UIImage, cgImage: CGImage, visionModel: VNCoreMLModel) async throws -> ObjectDetectionPass {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<ObjectDetectionPass, Error>) in
            let request = VNCoreMLRequest(model: visionModel) { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let pass = Self.objectDetectionPass(
                    from: request.results,
                    minimumConfidence: self.minimumConfidence
                )

                if pass.labels.isEmpty {
                    continuation.resume(throwing: RecognitionError.noResults)
                } else {
                    continuation.resume(returning: pass)
                }
            }
            request.imageCropAndScaleOption = .scaleFit

            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let handler = VNImageRequestHandler(cgImage: cgImage, orientation: image.cgImagePropertyOrientation)
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func classifiedLabels(in image: UIImage, cgImage: CGImage, visionModel: VNCoreMLModel) async throws -> [RecognizedLabel] {
        var labels: [RecognizedLabel] = []
        let cropOptions: [VNImageCropAndScaleOption] = [.centerCrop, .scaleFit]

        for cropOption in cropOptions {
            let passLabels = try await recognizedLabels(
                in: image,
                cgImage: cgImage,
                visionModel: visionModel,
                cropOption: cropOption,
                minimumConfidence: 0,
                source: .classification
            )
            labels += passLabels.prefix(24)
        }

        return Self.mergedLabels(from: labels, limit: 24)
    }

    private func recognizedLabels(
        in image: UIImage,
        cgImage: CGImage,
        visionModel: VNCoreMLModel,
        cropOption: VNImageCropAndScaleOption,
        minimumConfidence: Double,
        source: RecognitionSource
    ) async throws -> [RecognizedLabel] {
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[RecognizedLabel], Error>) in
            let request = VNCoreMLRequest(model: visionModel) { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let labels = Self.labels(from: request.results, minimumConfidence: minimumConfidence, source: source)

                if labels.isEmpty {
                    continuation.resume(throwing: RecognitionError.noResults)
                } else {
                    continuation.resume(returning: labels)
                }
            }
            request.imageCropAndScaleOption = cropOption

            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let handler = VNImageRequestHandler(cgImage: cgImage, orientation: image.cgImagePropertyOrientation)
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func loadDetectionModel() throws -> VNCoreMLModel? {
        modelLock.lock()
        defer {
            modelLock.unlock()
        }

        if let modelLoadResult {
            return try modelLoadResult.get()
        }

        do {
            guard let modelURL = bundle.url(forResource: modelResourceName, withExtension: "mlmodelc") else {
                modelLoadResult = .success(nil)
                return nil
            }

            let mlModel = try MLModel(contentsOf: modelURL)
            let visionModel = try VNCoreMLModel(for: mlModel)
            visionModel.featureProvider = ObjectDetectionThresholdProvider(
                iouThreshold: 0.45,
                confidenceThreshold: minimumConfidence
            )
            modelLoadResult = .success(visionModel)
            return visionModel
        } catch {
            modelLoadResult = .failure(error)
            throw error
        }
    }

    private func loadClassificationFallbackModel() throws -> VNCoreMLModel? {
        classificationModelLock.lock()
        defer {
            classificationModelLock.unlock()
        }

        if let classificationModelLoadResult {
            return try classificationModelLoadResult.get()
        }

        do {
            guard let modelURL = bundle.url(forResource: classificationFallbackModelResourceName, withExtension: "mlmodelc") else {
                classificationModelLoadResult = .success(nil)
                return nil
            }

            let mlModel = try MLModel(contentsOf: modelURL)
            let visionModel = try VNCoreMLModel(for: mlModel)
            classificationModelLoadResult = .success(visionModel)
            return visionModel
        } catch {
            classificationModelLoadResult = .failure(error)
            throw error
        }
    }

    private static func objectDetectionPass(from results: [Any]?, minimumConfidence: Double) -> ObjectDetectionPass {
        if let objectObservations = results as? [VNRecognizedObjectObservation] {
            return objectDetectionPass(from: objectObservations, minimumConfidence: minimumConfidence)
        }

        let labels = labels(from: results, minimumConfidence: minimumConfidence, source: .objectDetection)
        return ObjectDetectionPass(labels: labels, cropCandidates: [])
    }

    private static func objectDetectionPass(
        from observations: [VNRecognizedObjectObservation],
        minimumConfidence: Double
    ) -> ObjectDetectionPass {
        var labels: [RecognizedLabel] = []
        var cropCandidates: [ObjectCropCandidate] = []

        for observation in observations {
            let region = RecognitionRegion(visionBoundingBox: observation.boundingBox)
            let observationLabels = observation.labels.prefix(2).compactMap { label -> RecognizedLabel? in
                let confidence = Double(label.confidence)
                guard confidence >= minimumConfidence else {
                    return nil
                }
                return RecognizedLabel(
                    label: label.identifier,
                    confidence: confidence,
                    source: .objectDetection,
                    region: region
                )
            }

            guard !observationLabels.isEmpty else {
                continue
            }

            labels += observationLabels
            cropCandidates.append(
                ObjectCropCandidate(
                    boundingBox: observation.boundingBox,
                    confidence: observationLabels.map(\.normalizedConfidence).max() ?? 0
                )
            )
        }

        return ObjectDetectionPass(
            labels: mergedLabels(from: labels, limit: 16),
            cropCandidates: cropCandidates
        )
    }

    private static func labels(from results: [Any]?, minimumConfidence: Double, source: RecognitionSource) -> [RecognizedLabel] {
        if let objectObservations = results as? [VNRecognizedObjectObservation] {
            return labels(from: objectObservations, minimumConfidence: minimumConfidence, source: source)
        }

        if let classificationObservations = results as? [VNClassificationObservation] {
            return classificationObservations
                .prefix(24)
                .map { RecognizedLabel(label: $0.identifier, confidence: Double($0.confidence), source: source) }
        }

        if let featureObservations = results as? [VNCoreMLFeatureValueObservation] {
            return labels(from: featureObservations, minimumConfidence: minimumConfidence, source: source)
        }

        return []
    }

    private static func labels(from observations: [VNRecognizedObjectObservation], minimumConfidence: Double, source: RecognitionSource) -> [RecognizedLabel] {
        let labels = observations.flatMap { observation in
            let region = RecognitionRegion(visionBoundingBox: observation.boundingBox)
            return observation.labels.prefix(2).compactMap { label -> RecognizedLabel? in
                let confidence = Double(label.confidence)
                guard confidence >= minimumConfidence else {
                    return nil
                }
                return RecognizedLabel(label: label.identifier, confidence: confidence, source: source, region: region)
            }
        }
        return mergedLabels(from: labels, limit: 16)
    }

    private static func labels(from observations: [VNCoreMLFeatureValueObservation], minimumConfidence: Double, source: RecognitionSource) -> [RecognizedLabel] {
        guard
            let confidenceObservation = observations.first(where: { $0.featureName == "confidence" }),
            let confidenceArray = confidenceObservation.featureValue.multiArrayValue,
            confidenceArray.shape.count == 2
        else {
            return []
        }

        let rowCount = confidenceArray.shape[0].intValue
        let columnCount = min(confidenceArray.shape[1].intValue, objectDetectionLabels.count)
        guard rowCount > 0, columnCount > 0 else {
            return []
        }

        var labels: [RecognizedLabel] = []
        for row in 0..<rowCount {
            var bestIndex = 0
            var bestConfidence = 0.0
            for column in 0..<columnCount {
                let confidence = confidenceArray[[row as NSNumber, column as NSNumber]].doubleValue
                if confidence > bestConfidence {
                    bestIndex = column
                    bestConfidence = confidence
                }
            }

            if bestConfidence >= minimumConfidence {
                labels.append(RecognizedLabel(label: objectDetectionLabels[bestIndex], confidence: bestConfidence, source: source))
            }
        }

        return mergedLabels(from: labels, limit: 16)
    }

    private static func mergedLabels(from labels: [RecognizedLabel], limit: Int) -> [RecognizedLabel] {
        var bestLabels: [String: RecognizedLabel] = [:]
        for item in labels {
            let normalizedLabel = item.label.normalizedForLookup
            guard !normalizedLabel.isEmpty else {
                continue
            }

            let key = "\(item.source.rawValue)|\(normalizedLabel)"
            if let existing = bestLabels[key], existing.weightedScore >= item.weightedScore {
                continue
            }
            bestLabels[key] = item
        }

        return Array(bestLabels.values.sorted { $0.weightedScore > $1.weightedScore }.prefix(limit))
    }

    private static func semanticCrops(
        from candidates: [ObjectCropCandidate],
        image: UIImage,
        maxCount: Int = 5
    ) -> [SemanticCrop] {
        var crops: [SemanticCrop] = []
        var usedBoxes: [CGRect] = []

        for candidate in candidates.sorted(by: { $0.confidence > $1.confidence }) {
            guard
                let paddedBox = paddedUnitBox(candidate.boundingBox, padding: 0.18),
                isUsefulCropBox(paddedBox),
                !usedBoxes.contains(where: { intersectionOverUnion($0, paddedBox) > 0.72 }),
                let cropImage = image.cropped(visionBoundingBox: paddedBox)
            else {
                continue
            }

            crops.append(SemanticCrop(image: cropImage, region: RecognitionRegion(visionBoundingBox: paddedBox)))
            usedBoxes.append(paddedBox)

            if crops.count >= maxCount {
                break
            }
        }

        if crops.isEmpty, let centerCrop = image.centerObjectCrop() {
            crops.append(centerCrop)
        }

        return crops
    }

    private static func paddedUnitBox(_ box: CGRect, padding: CGFloat) -> CGRect? {
        guard let clampedBox = unitBox(box) else {
            return nil
        }

        let padded = clampedBox.insetBy(
            dx: -clampedBox.width * padding,
            dy: -clampedBox.height * padding
        )
        return unitBox(padded)
    }

    private static func unitBox(_ box: CGRect) -> CGRect? {
        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        let clamped = box.standardized.intersection(unit)
        guard !clamped.isNull, clamped.width > 0, clamped.height > 0 else {
            return nil
        }
        return clamped
    }

    private static func isUsefulCropBox(_ box: CGRect) -> Bool {
        let area = box.width * box.height
        return area >= 0.01 && area <= 0.92 && box.width >= 0.06 && box.height >= 0.06
    }

    private static func intersectionOverUnion(_ lhs: CGRect, _ rhs: CGRect) -> CGFloat {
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

    #if DEBUG
    private static func log(labels: [RecognizedLabel]) {
        let summary = labels
            .prefix(12)
            .map { "\($0.source.displayName):\($0.label)=\(Int($0.normalizedConfidence * 100))%" }
            .joined(separator: ", ")
        print("SnapWords recognition labels: \(summary)")
    }
    #endif

    private static let objectDetectionLabels = [
        "person", "bicycle", "car", "motorbike", "aeroplane", "bus", "train", "truck",
        "boat", "traffic light", "fire hydrant", "stop sign", "parking meter", "bench",
        "bird", "cat", "dog", "horse", "sheep", "cow", "elephant", "bear", "zebra",
        "giraffe", "backpack", "umbrella", "handbag", "tie", "suitcase", "frisbee",
        "skis", "snowboard", "sports ball", "kite", "baseball bat", "baseball glove",
        "skateboard", "surfboard", "tennis racket", "bottle", "wine glass", "cup",
        "fork", "knife", "spoon", "bowl", "banana", "apple", "sandwich", "orange",
        "broccoli", "carrot", "hot dog", "pizza", "donut", "cake", "chair", "sofa",
        "pottedplant", "bed", "diningtable", "toilet", "tvmonitor", "laptop", "mouse",
        "remote", "keyboard", "cell phone", "microwave", "oven", "toaster", "sink",
        "refrigerator", "book", "clock", "vase", "scissors", "teddy bear", "hair drier",
        "toothbrush"
    ]
}

private struct ObjectDetectionPass {
    let labels: [RecognizedLabel]
    let cropCandidates: [ObjectCropCandidate]
}

private struct ObjectCropCandidate {
    let boundingBox: CGRect
    let confidence: Double
}

private struct SemanticCrop {
    let image: UIImage
    let region: RecognitionRegion
}

private final class ObjectDetectionThresholdProvider: MLFeatureProvider {
    let iouThreshold: Double
    let confidenceThreshold: Double

    var featureNames: Set<String> {
        ["iouThreshold", "confidenceThreshold"]
    }

    init(iouThreshold: Double, confidenceThreshold: Double) {
        self.iouThreshold = iouThreshold
        self.confidenceThreshold = confidenceThreshold
    }

    func featureValue(for featureName: String) -> MLFeatureValue? {
        switch featureName {
        case "iouThreshold":
            return MLFeatureValue(double: iouThreshold)
        case "confidenceThreshold":
            return MLFeatureValue(double: confidenceThreshold)
        default:
            return nil
        }
    }
}

private extension UIImage {
    func normalizedForRecognition() -> UIImage {
        guard imageOrientation != .up else {
            return self
        }

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }

    func cropped(visionBoundingBox box: CGRect) -> UIImage? {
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

        return cropped(pixelRect: pixelRect)
    }

    func centerObjectCrop() -> SemanticCrop? {
        guard let cgImage else {
            return nil
        }

        let imageBounds = CGRect(
            x: 0,
            y: 0,
            width: CGFloat(cgImage.width),
            height: CGFloat(cgImage.height)
        )
        let side = min(imageBounds.width, imageBounds.height) * 0.78
        let pixelRect = CGRect(
            x: imageBounds.midX - side / 2,
            y: imageBounds.midY - side / 2,
            width: side,
            height: side
        ).integral

        guard let image = cropped(pixelRect: pixelRect) else {
            return nil
        }

        return SemanticCrop(
            image: image,
            region: RecognitionRegion(
                x: pixelRect.minX / imageBounds.width,
                y: 1 - pixelRect.maxY / imageBounds.height,
                width: pixelRect.width / imageBounds.width,
                height: pixelRect.height / imageBounds.height
            )
        )
    }

    private func cropped(pixelRect: CGRect) -> UIImage? {
        guard
            let cgImage,
            !pixelRect.isNull,
            pixelRect.width >= 8,
            pixelRect.height >= 8,
            let croppedImage = cgImage.cropping(to: pixelRect)
        else {
            return nil
        }

        return UIImage(cgImage: croppedImage, scale: scale, orientation: .up)
    }

    var cgImagePropertyOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up:
            return .up
        case .down:
            return .down
        case .left:
            return .left
        case .right:
            return .right
        case .upMirrored:
            return .upMirrored
        case .downMirrored:
            return .downMirrored
        case .leftMirrored:
            return .leftMirrored
        case .rightMirrored:
            return .rightMirrored
        @unknown default:
            return .up
        }
    }
}
