import SwiftUI
import UIKit

struct CandidateSelectionView: View {
    @ObservedObject var viewModel: AppViewModel
    let onSelect: (WordEntry) -> Void
    let onRetake: () -> Void

    @State private var showManualWordPicker = false

    private let annotationScoreThreshold = 0.56

    private var visibleAnnotationResults: [RecognitionResult] {
        let sortedResults = viewModel.recognitionResults
            .filter { result in
                result.matchedWord != nil
                    && result.region != nil
                    && result.normalizedScore >= annotationScoreThreshold
            }
            .sorted { $0.normalizedScore > $1.normalizedScore }

        return nonOverlappingAnnotations(from: sortedResults, limit: 6)
    }

    private func nonOverlappingAnnotations(
        from sortedResults: [RecognitionResult],
        limit: Int
    ) -> [RecognitionResult] {
        var selected: [RecognitionResult] = []

        for result in sortedResults {
            guard let region = result.region else {
                continue
            }

            let overlapsExisting = selected.contains { existing in
                guard let existingRegion = existing.region else {
                    return false
                }
                return intersectionOverUnion(region.visionBoundingBox, existingRegion.visionBoundingBox) > 0.48
            }

            guard !overlapsExisting else {
                continue
            }

            selected.append(result)
            if selected.count >= limit {
                break
            }
        }

        return selected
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                AnnotatedRecognitionImageView(
                    image: viewModel.selectedImage,
                    results: visibleAnnotationResults,
                    height: 340,
                    onSelect: onSelect
                )

                if viewModel.isRecognizing {
                    VStack(spacing: 12) {
                        ProgressView()
                            .controlSize(.large)
                        Text("正在识别照片里的物品...")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(24)
                } else {
                    candidatesContent
                }

                HStack(spacing: 12) {
                    Button("重新拍照", action: onRetake)
                        .buttonStyle(.bordered)
                    Button {
                        Task {
                            await viewModel.recognizeSelectedImage()
                        }
                    } label: {
                        Label("重新识别", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity, alignment: .center)

                Button {
                    showManualWordPicker = true
                } label: {
                    Label("手动选择单词", systemImage: "magnifyingglass")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .padding(20)
        }
        .navigationTitle("识别结果")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showManualWordPicker) {
            NavigationStack {
                ManualWordPickerView(words: viewModel.vocabularyStore.entries) { word in
                    showManualWordPicker = false
                    onSelect(word)
                }
            }
        }
        .task {
            if viewModel.recognitionResults.isEmpty && !viewModel.isRecognizing {
                await viewModel.recognizeSelectedImage()
            }
        }
    }

    @ViewBuilder
    private var candidatesContent: some View {
        if viewModel.recognitionResults.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "camera.metering.unknown")
                    .font(.system(size: 42))
                    .foregroundStyle(.secondary)
                Text(viewModel.recognitionMessage ?? "暂时无法识别这张图片。请让要学习的物品更清晰、少遮挡。")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(24)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                if visibleAnnotationResults.isEmpty {
                    Text("没有高匹配单词。可以重新拍摄，或手动选择要学习的单词。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 4)
                } else if let message = viewModel.recognitionMessage {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                #if DEBUG
                DisclosureGroup("调试信息") {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(viewModel.recognitionResults) { result in
                            CandidateRow(result: result) {
                                if let word = result.matchedWord {
                                    onSelect(word)
                                }
                            }
                            .disabled(result.matchedWord == nil)
                        }

                        RecognitionDebugPanel(results: viewModel.recognitionResults)
                    }
                    .padding(.top, 8)
                }
                .font(.callout.weight(.semibold))
                #endif
            }
        }
    }
}

private struct AnnotatedRecognitionImageView: View {
    let image: UIImage?
    let results: [RecognitionResult]
    let height: CGFloat
    let onSelect: (WordEntry) -> Void

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()

                GeometryReader { proxy in
                    ForEach(results) { result in
                        if let word = result.matchedWord, let region = result.region {
                            let rect = displayRect(
                                for: region,
                                imageSize: image.size,
                                viewSize: proxy.size
                            )
                            let position = tagPosition(in: rect, viewSize: proxy.size)

                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(Color.accentColor.opacity(0.72), lineWidth: 2)
                                .frame(width: max(rect.width, 18), height: max(rect.height, 18))
                                .position(x: rect.midX, y: rect.midY)

                            Button {
                                onSelect(word)
                            } label: {
                                Text(word.word)
                                    .font(.caption.weight(.bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(.blue, in: Capsule())
                                    .shadow(color: .black.opacity(0.24), radius: 4, x: 0, y: 2)
                            }
                            .buttonStyle(.plain)
                            .position(position)
                            .accessibilityLabel("\(word.word)，\(word.translation)")
                        }
                    }
                }
            } else {
                ZStack {
                    Color(.tertiarySystemFill)
                    Image(systemName: "photo")
                        .font(.system(size: 36))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func displayRect(
        for region: RecognitionRegion,
        imageSize: CGSize,
        viewSize: CGSize
    ) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, viewSize.width > 0, viewSize.height > 0 else {
            return CGRect(x: viewSize.width / 2, y: viewSize.height / 2, width: 1, height: 1)
        }

        let scale = max(viewSize.width / imageSize.width, viewSize.height / imageSize.height)
        let displayedSize = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let origin = CGPoint(
            x: (viewSize.width - displayedSize.width) / 2,
            y: (viewSize.height - displayedSize.height) / 2
        )
        let box = region.visionBoundingBox

        return CGRect(
            x: origin.x + box.minX * displayedSize.width,
            y: origin.y + (1 - box.maxY) * displayedSize.height,
            width: box.width * displayedSize.width,
            height: box.height * displayedSize.height
        )
    }

    private func tagPosition(in rect: CGRect, viewSize: CGSize) -> CGPoint {
        let x = min(max(rect.midX, 46), max(viewSize.width - 46, 46))
        let y = min(max(rect.minY + 18, 18), max(viewSize.height - 18, 18))
        return CGPoint(x: x, y: y)
    }
}

struct ManualWordPickerView: View {
    let words: [WordEntry]
    let onSelect: (WordEntry) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var filteredWords: [WordEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return words
        }

        let normalizedQuery = query.normalizedForLookup
        return words.filter { word in
            word.word.normalizedForLookup.contains(normalizedQuery)
                || word.translation.contains(query)
                || word.category.normalizedForLookup.contains(normalizedQuery)
                || word.aliases.contains { $0.normalizedForLookup.contains(normalizedQuery) }
                || word.modelLabels.contains { $0.normalizedForLookup.contains(normalizedQuery) }
        }
    }

    var body: some View {
        List {
            if filteredWords.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 34))
                        .foregroundStyle(.secondary)
                    Text("没有找到匹配单词")
                        .font(.headline)
                    Text("换一个关键词试试。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                ForEach(filteredWords) { word in
                    Button {
                        onSelect(word)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(word.word)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(word.translation)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Text(word.exampleSentence)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
        .navigationTitle("手动选择单词")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "搜索英文或中文")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("关闭") {
                    dismiss()
                }
            }
        }
    }
}

private struct CandidateRow: View {
    let result: RecognitionResult
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(result.displayWord)
                        .font(.title3.weight(.semibold))
                    Text(result.displayTranslation)
                        .font(.body)
                        .foregroundStyle(.secondary)
                    #if DEBUG
                    Text(result.sourceSummary)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    #endif
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(result.confidenceText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(confidenceColor)
                    Text("\(Int(result.normalizedScore * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var confidenceColor: Color {
        if result.normalizedScore >= 0.75 {
            return .green
        }
        if result.normalizedScore >= 0.45 {
            return .orange
        }
        return .red
    }
}

#if DEBUG
private struct RecognitionDebugPanel: View {
    let results: [RecognitionResult]

    private var sourceGroups: [(source: RecognitionSource, labels: [RecognizedLabel])] {
        RecognitionSource.allCases.compactMap { source in
            let labels = results
                .flatMap(\.evidence)
                .filter { $0.source == source }
            let dedupedLabels = deduplicate(labels)
                .sorted { $0.weightedScore > $1.weightedScore }
            guard !dedupedLabels.isEmpty else {
                return nil
            }
            return (source: source, labels: Array(dedupedLabels.prefix(8)))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("识别调试", systemImage: "wrench.and.screwdriver")
                .font(.headline)

            ForEach(sourceGroups, id: \.source) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Text(group.source.displayName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    ForEach(group.labels, id: \.self) { label in
                        HStack(spacing: 8) {
                            Text(label.label)
                                .font(.caption)
                                .lineLimit(1)
                            Spacer()
                            Text("\(Int(label.normalizedConfidence * 100))%")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Text("权重 \(Int(label.weightedScore * 100))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                .padding(10)
                .background(Color(.tertiarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func deduplicate(_ labels: [RecognizedLabel]) -> [RecognizedLabel] {
        var bestByLabel: [String: RecognizedLabel] = [:]
        for label in labels {
            let key = label.label.normalizedForLookup
            if let existing = bestByLabel[key], existing.weightedScore >= label.weightedScore {
                continue
            }
            bestByLabel[key] = label
        }
        return Array(bestByLabel.values)
    }
}
#endif
