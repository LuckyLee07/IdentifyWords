import SwiftUI

struct SavedCardDetailView: View {
    let card: SavedWordCard
    let imageURL: URL?
    let speechService: SpeechService
    let onDelete: () -> Void

    @State private var showDeleteAlert = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ImagePreview(image: nil, imageURL: imageURL, height: 250)
                content
                actions
            }
            .padding(20)
        }
        .navigationTitle(card.word)
        .navigationBarTitleDisplayMode(.inline)
        .alert("删除这张单词卡？", isPresented: $showDeleteAlert) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive, action: onDelete)
        } message: {
            Text("删除后会移除这张单词卡和本地图片。")
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(card.word)
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                Spacer()
                Text(card.partOfSpeech.localizedPartOfSpeech)
                    .font(.callout.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(Capsule())
            }
            Text(card.translation)
                .font(.title2.weight(.semibold))
            if let phonetic = card.phonetic {
                Text(phonetic)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            Divider()
            Text(card.exampleSentence)
                .font(.title3.weight(.medium))
            Text(card.exampleTranslation)
                .font(.body)
                .foregroundStyle(.secondary)
            Divider()
            Text("已复习 \(card.reviewCount) 次 · \(card.masteryStatus.title)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text("\(card.reviewDueText) · 连续答对 \(card.correctStreak) 次 · 答错 \(card.mistakeCount) 次")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var actions: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    speechService.speak(card.word)
                } label: {
                    Label("播放单词", systemImage: "speaker.wave.2.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    speechService.speak(card.exampleSentence)
                } label: {
                    Label("播放例句", systemImage: "text.bubble.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }

            Button(role: .destructive) {
                showDeleteAlert = true
            } label: {
                Label("删除单词卡", systemImage: "trash")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }
}
