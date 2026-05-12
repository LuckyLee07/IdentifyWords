import SwiftUI
import UIKit

struct WordCardView: View {
    let word: WordEntry
    let image: UIImage?
    let speechService: SpeechService
    let saveAction: () -> SaveCardResult
    var recognitionResult: RecognitionResult?
    var wordsForCorrection: [WordEntry] = []
    var confirmRecognitionAction: (() -> RecognitionFeedbackRecord?)?
    var correctRecognitionAction: ((WordEntry) -> RecognitionFeedbackRecord?)?
    var correctedWordSelectionAction: ((WordEntry) -> Void)?

    @State private var saveResult: SaveCardResult?
    @State private var showSavedAlert = false
    @State private var showCorrectionPicker = false
    @State private var feedbackMessage: String?
    @State private var showFeedbackAlert = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ImagePreview(image: image, imageURL: nil, height: 250)
                wordContent
                pronunciationActions
                recognitionFeedbackActions
                Button {
                    saveResult = saveAction()
                    showSavedAlert = true
                } label: {
                    Label("保存到我的单词卡", systemImage: "tray.and.arrow.down.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(20)
        }
        .navigationTitle("单词卡")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showCorrectionPicker) {
            NavigationStack {
                ManualWordPickerView(words: wordsForCorrection) { correctedWord in
                    showCorrectionPicker = false
                    handleCorrection(correctedWord)
                }
            }
        }
        .alert(saveAlertTitle, isPresented: $showSavedAlert) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(saveAlertMessage)
        }
        .alert("已记录反馈", isPresented: $showFeedbackAlert) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(feedbackMessage ?? "这次识别反馈已保存到本地。")
        }
    }

    private var saveAlertTitle: String {
        guard let saveResult else {
            return "已保存"
        }

        switch saveResult.status {
        case .created:
            return "已保存"
        case .alreadyExists:
            return "已在单词卡中"
        }
    }

    private var saveAlertMessage: String {
        guard let saveResult else {
            return "单词卡已保存。"
        }

        switch saveResult.status {
        case .created:
            return "\(saveResult.card.word) 已添加到我的单词卡。"
        case .alreadyExists:
            return "\(saveResult.card.word) 已在我的单词卡中，不会重复保存。"
        }
    }

    private var wordContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(word.word)
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                Spacer()
                Text(word.displayPartOfSpeech)
                    .font(.callout.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(Capsule())
            }

            Text(word.translation)
                .font(.title2.weight(.semibold))
            if let phonetic = word.phonetic {
                Text(phonetic)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Text(word.exampleSentence)
                .font(.title3.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
            Text(word.exampleTranslation)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var pronunciationActions: some View {
        HStack(spacing: 12) {
            Button {
                speechService.speak(word.word)
            } label: {
                Label("播放单词", systemImage: "speaker.wave.2.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Button {
                speechService.speak(word.exampleSentence)
            } label: {
                Label("播放例句", systemImage: "text.bubble.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    private var recognitionFeedbackActions: some View {
        if recognitionResult != nil {
            HStack(spacing: 12) {
                Button {
                    if confirmRecognitionAction?() != nil {
                        feedbackMessage = "已记录：\(word.word) 识别正确。"
                    } else {
                        feedbackMessage = "当前没有可记录的识别上下文。"
                    }
                    showFeedbackAlert = true
                } label: {
                    Label("识别正确", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    showCorrectionPicker = true
                } label: {
                    Label("不是这个", systemImage: "xmark.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func handleCorrection(_ correctedWord: WordEntry) {
        if correctedWord.id == word.id {
            if confirmRecognitionAction?() != nil {
                feedbackMessage = "已记录：\(word.word) 识别正确。"
            } else {
                feedbackMessage = "当前没有可记录的识别上下文。"
            }
            showFeedbackAlert = true
            return
        }

        if correctRecognitionAction?(correctedWord) != nil {
            feedbackMessage = "已记录：\(word.word) 应改为 \(correctedWord.word)。"
        } else {
            feedbackMessage = "当前没有可记录的识别上下文。"
        }
        showFeedbackAlert = true
        correctedWordSelectionAction?(correctedWord)
    }
}
