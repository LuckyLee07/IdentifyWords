import CoreGraphics
import CoreML
import Foundation
import UIKit

final class MobileCLIPSemanticService {
    private let imageModelResourceName: String
    private let textModelResourceName: String
    private let tokenResourceName: String
    private let bundle: Bundle

    private let lock = NSLock()
    private var imageModelResult: Result<MLModel?, Error>?
    private var textModelResult: Result<MLModel?, Error>?
    private var tokenEntriesResult: Result<[String: MobileCLIPTokenEntry], Error>?
    private var embeddingCache: [String: MobileCLIPTextEmbedding]?
    private var embeddingCacheSignature: String?

    init(
        imageModelResourceName: String = "MobileCLIPS0Image",
        textModelResourceName: String = "MobileCLIPS0Text",
        tokenResourceName: String = "mobileclip_text_tokens",
        bundle: Bundle = .main
    ) {
        self.imageModelResourceName = imageModelResourceName
        self.textModelResourceName = textModelResourceName
        self.tokenResourceName = tokenResourceName
        self.bundle = bundle
    }

    func labels(
        image: UIImage,
        vocabulary: [WordEntry],
        limit: Int = 6,
        source: RecognitionSource = .semantic,
        region: RecognitionRegion? = nil
    ) async -> [RecognizedLabel] {
        await Task.detached(priority: .userInitiated) {
            (try? self.semanticLabels(
                image: image,
                vocabulary: vocabulary,
                limit: limit,
                source: source,
                region: region
            )) ?? []
        }.value
    }

    func imageEmbedding(for image: UIImage) async -> [Float]? {
        await Task.detached(priority: .userInitiated) {
            let embedding = try? self.imageEmbedding(image: image)
            return embedding?.isEmpty == false ? embedding : nil
        }.value
    }

    private func semanticLabels(
        image: UIImage,
        vocabulary: [WordEntry],
        limit: Int,
        source: RecognitionSource,
        region: RecognitionRegion?
    ) throws -> [RecognizedLabel] {
        let imageEmbedding = try imageEmbedding(image: image)
        guard !imageEmbedding.isEmpty else {
            return []
        }

        let textEmbeddings = try embeddings(for: vocabulary)

        return textEmbeddings
            .map { item in
                let score = dot(imageEmbedding, item.embedding)
                let confidence = min(max((Double(score) + 1.0) / 2.0, 0), 1)
                return RecognizedLabel(label: item.word.word, confidence: confidence, source: source, region: region)
            }
            .sorted { $0.weightedScore > $1.weightedScore }
            .prefix(limit)
            .map { $0 }
    }

    private func embeddings(for vocabulary: [WordEntry]) throws -> [MobileCLIPTextEmbedding] {
        let signature = vocabularySignature(for: vocabulary)

        lock.lock()
        if let embeddingCache, embeddingCacheSignature == signature {
            let cached = vocabulary.compactMap { embeddingCache[$0.id] }
            lock.unlock()
            return cached
        }
        lock.unlock()

        if let persistentCache = loadPersistentEmbeddingCache(for: vocabulary, signature: signature) {
            lock.lock()
            embeddingCache = persistentCache
            embeddingCacheSignature = signature
            let cached = vocabulary.compactMap { persistentCache[$0.id] }
            lock.unlock()
            return cached
        }

        guard let textModel = try loadTextModel() else {
            return []
        }

        let tokenEntries = try loadTokenEntries()
        var nextCache: [String: MobileCLIPTextEmbedding] = [:]
        nextCache.reserveCapacity(vocabulary.count)

        for word in vocabulary {
            guard let tokenEntry = tokenEntries[word.id] else {
                continue
            }

            var vectors: [[Float]] = []
            vectors.reserveCapacity(tokenEntry.tokens.count)
            for tokens in tokenEntry.tokens {
                vectors.append(try embedding(for: tokens, model: textModel))
            }

            let averaged = average(vectors)
            nextCache[word.id] = MobileCLIPTextEmbedding(word: word, embedding: averaged)
        }

        savePersistentEmbeddingCache(nextCache, signature: signature)

        lock.lock()
        embeddingCache = nextCache
        embeddingCacheSignature = signature
        let cached = vocabulary.compactMap { nextCache[$0.id] }
        lock.unlock()

        return cached
    }

    private func vocabularySignature(for vocabulary: [WordEntry]) -> String {
        let vocabularyPart = vocabulary.map { "\($0.id)=\($0.word)" }.joined(separator: "|")
        return "\(textModelResourceName)|\(tokenResourceName)|\(vocabularyPart)"
    }

    private func loadPersistentEmbeddingCache(
        for vocabulary: [WordEntry],
        signature: String
    ) -> [String: MobileCLIPTextEmbedding]? {
        guard let cacheURL = persistentEmbeddingCacheURL(for: signature) else {
            return nil
        }

        do {
            let data = try Data(contentsOf: cacheURL)
            let payload = try PropertyListDecoder().decode(MobileCLIPTextEmbeddingCache.self, from: data)
            guard payload.version == 1 else {
                return nil
            }

            let wordsByID = Dictionary(uniqueKeysWithValues: vocabulary.map { ($0.id, $0) })
            var cache: [String: MobileCLIPTextEmbedding] = [:]
            cache.reserveCapacity(payload.entries.count)

            for entry in payload.entries {
                guard let word = wordsByID[entry.id] else {
                    continue
                }
                cache[entry.id] = MobileCLIPTextEmbedding(word: word, embedding: entry.embedding)
            }

            return cache.count == vocabulary.count ? cache : nil
        } catch {
            return nil
        }
    }

    private func savePersistentEmbeddingCache(
        _ cache: [String: MobileCLIPTextEmbedding],
        signature: String
    ) {
        guard let cacheURL = persistentEmbeddingCacheURL(for: signature) else {
            return
        }

        do {
            let entries = cache.values
                .map { MobileCLIPTextEmbeddingCache.Entry(id: $0.word.id, embedding: $0.embedding) }
                .sorted { $0.id < $1.id }
            let payload = MobileCLIPTextEmbeddingCache(version: 1, entries: entries)
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .binary
            let data = try encoder.encode(payload)
            try FileManager.default.createDirectory(
                at: cacheURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: cacheURL, options: .atomic)
        } catch {
            return
        }
    }

    private func persistentEmbeddingCacheURL(for signature: String) -> URL? {
        guard let directory = FileManager.default.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first else {
            return nil
        }

        return directory
            .appendingPathComponent("SnapWords", isDirectory: true)
            .appendingPathComponent("MobileCLIPTextEmbeddings-\(stableHash(signature)).plist")
    }

    private func stableHash(_ value: String) -> String {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1_099_511_628_211
        }
        return String(hash, radix: 16)
    }

    private func loadImageModel() throws -> MLModel? {
        try loadModel(named: imageModelResourceName, cachedBy: \.imageModelResult)
    }

    private func loadTextModel() throws -> MLModel? {
        try loadModel(named: textModelResourceName, cachedBy: \.textModelResult)
    }

    private func imageEmbedding(image: UIImage) throws -> [Float] {
        guard
            let imageModel = try loadImageModel(),
            let pixelBuffer = image.mobileCLIPPixelBuffer(size: CGSize(width: 256, height: 256))
        else {
            return []
        }

        return try embedding(for: pixelBuffer, model: imageModel)
    }

    private func loadModel(named resourceName: String, cachedBy keyPath: ReferenceWritableKeyPath<MobileCLIPSemanticService, Result<MLModel?, Error>?>) throws -> MLModel? {
        lock.lock()
        defer {
            lock.unlock()
        }

        if let cached = self[keyPath: keyPath] {
            return try cached.get()
        }

        do {
            guard let modelURL = bundle.url(forResource: resourceName, withExtension: "mlmodelc") else {
                self[keyPath: keyPath] = .success(nil)
                return nil
            }
            let model = try MLModel(contentsOf: modelURL)
            self[keyPath: keyPath] = .success(model)
            return model
        } catch {
            self[keyPath: keyPath] = .failure(error)
            throw error
        }
    }

    private func loadTokenEntries() throws -> [String: MobileCLIPTokenEntry] {
        lock.lock()
        defer {
            lock.unlock()
        }

        if let tokenEntriesResult {
            return try tokenEntriesResult.get()
        }

        do {
            guard let tokenURL = bundle.url(forResource: tokenResourceName, withExtension: "json") else {
                tokenEntriesResult = .success([:])
                return [:]
            }
            let entries = try JSONDecoder().decode([MobileCLIPTokenEntry].self, from: Data(contentsOf: tokenURL))
            let keyedEntries = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
            tokenEntriesResult = .success(keyedEntries)
            return keyedEntries
        } catch {
            tokenEntriesResult = .failure(error)
            throw error
        }
    }

    private func embedding(for pixelBuffer: CVPixelBuffer, model: MLModel) throws -> [Float] {
        let input = try MLDictionaryFeatureProvider(dictionary: [
            "image": MLFeatureValue(pixelBuffer: pixelBuffer)
        ])
        let output = try model.prediction(from: input)
        guard let multiArray = output.featureValue(for: "final_emb_1")?.multiArrayValue else {
            return []
        }
        return normalized(values(from: multiArray))
    }

    private func embedding(for tokens: [Int32], model: MLModel) throws -> [Float] {
        let array = try MLMultiArray(shape: [1, 77], dataType: .int32)
        for index in 0..<min(tokens.count, 77) {
            array[index] = NSNumber(value: tokens[index])
        }

        let input = try MLDictionaryFeatureProvider(dictionary: [
            "text": MLFeatureValue(multiArray: array)
        ])
        let output = try model.prediction(from: input)
        guard let multiArray = output.featureValue(for: "final_emb_1")?.multiArrayValue else {
            return []
        }
        return normalized(values(from: multiArray))
    }

    private func values(from multiArray: MLMultiArray) -> [Float] {
        var values: [Float] = []
        values.reserveCapacity(multiArray.count)
        for index in 0..<multiArray.count {
            values.append(multiArray[index].floatValue)
        }
        return values
    }

    private func average(_ vectors: [[Float]]) -> [Float] {
        guard let first = vectors.first else {
            return []
        }

        var sum = Array(repeating: Float(0), count: first.count)
        for vector in vectors {
            for index in vector.indices {
                sum[index] += vector[index]
            }
        }

        let count = Float(vectors.count)
        return normalized(sum.map { $0 / count })
    }

    private func normalized(_ vector: [Float]) -> [Float] {
        let norm = sqrt(vector.reduce(Float(0)) { $0 + $1 * $1 })
        guard norm > 0 else {
            return vector
        }
        return vector.map { $0 / norm }
    }

    private func dot(_ lhs: [Float], _ rhs: [Float]) -> Float {
        guard lhs.count == rhs.count else {
            return 0
        }
        return zip(lhs, rhs).reduce(Float(0)) { $0 + $1.0 * $1.1 }
    }
}

private struct MobileCLIPTokenEntry: Decodable {
    let id: String
    let tokens: [[Int32]]
}

private struct MobileCLIPTextEmbedding {
    let word: WordEntry
    let embedding: [Float]
}

private struct MobileCLIPTextEmbeddingCache: Codable {
    struct Entry: Codable {
        let id: String
        let embedding: [Float]
    }

    let version: Int
    let entries: [Entry]
}

private extension UIImage {
    func mobileCLIPPixelBuffer(size targetSize: CGSize) -> CVPixelBuffer? {
        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]

        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            Int(targetSize.width),
            Int(targetSize.height),
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &pixelBuffer
        )

        guard status == kCVReturnSuccess, let pixelBuffer else {
            return nil
        }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer {
            CVPixelBufferUnlockBaseAddress(pixelBuffer, [])
        }

        guard
            let context = CGContext(
                data: CVPixelBufferGetBaseAddress(pixelBuffer),
                width: Int(targetSize.width),
                height: Int(targetSize.height),
                bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            )
        else {
            return nil
        }

        UIGraphicsPushContext(context)
        UIColor.black.setFill()
        UIRectFill(CGRect(origin: .zero, size: targetSize))

        let scale = max(targetSize.width / size.width, targetSize.height / size.height)
        let scaledSize = CGSize(width: size.width * scale, height: size.height * scale)
        let origin = CGPoint(
            x: (targetSize.width - scaledSize.width) / 2,
            y: (targetSize.height - scaledSize.height) / 2
        )
        draw(in: CGRect(origin: origin, size: scaledSize))
        UIGraphicsPopContext()

        return pixelBuffer
    }
}
