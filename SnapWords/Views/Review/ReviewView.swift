import SwiftUI

struct ReviewView: View {
    @ObservedObject var store: SavedCardStore
    let speechService: SpeechService

    @State private var currentIndex = 0
    @State private var showAnswer = false
    @State private var includeFutureCards = false

    private var reviewQueue: [SavedWordCard] {
        store.reviewQueue(includeFutureCards: includeFutureCards)
    }

    private var currentCard: SavedWordCard? {
        guard !reviewQueue.isEmpty else {
            return nil
        }
        return reviewQueue[min(currentIndex, reviewQueue.count - 1)]
    }

    var body: some View {
        ScrollView {
            if let card = currentCard {
                VStack(spacing: 20) {
                    ImagePreview(image: nil, imageURL: store.imageURL(for: card), height: 260)

                    VStack(spacing: 10) {
                        Text(card.translation)
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                        Text("这个用英语怎么说？")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        Text(card.reviewDueText)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.teal)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    if showAnswer {
                        answerView(card)
                    } else {
                        Button("显示答案") {
                            showAnswer = true
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    }
                }
                .padding(20)
            } else {
                if store.cards.isEmpty {
                    emptyState
                } else {
                    completeState
                }
            }
        }
        .navigationTitle(includeFutureCards ? "全部复习" : "今日复习")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: includeFutureCards) { _ in
            currentIndex = 0
            showAnswer = false
        }
    }

    private func answerView(_ card: SavedWordCard) -> some View {
        VStack(spacing: 16) {
            HStack(spacing: 10) {
                Text(card.word)
                    .font(.system(size: 42, weight: .bold, design: .rounded))
                Button {
                    speechService.speak(card.word)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.title3)
                }
                .buttonStyle(.bordered)
            }

            Text(card.exampleSentence)
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                StatPill(title: "连续答对", value: "\(card.correctStreak)")
                StatPill(title: "答错次数", value: "\(card.mistakeCount)")
            }

            HStack(spacing: 12) {
                Button {
                    mark(card, result: .needsReview)
                } label: {
                    Text("需要复习")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    mark(card, result: .known)
                } label: {
                    Text("我记住了")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var completeState: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.seal")
                .font(.system(size: 48))
                .foregroundStyle(.teal)
            Text("今天的卡片已复习完")
                .font(.title3.weight(.semibold))
            if let nextDueCard = store.nextDueCard {
                Text("下一张：\(nextDueCard.word) · \(nextDueCard.reviewDueText)")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button {
                includeFutureCards = true
            } label: {
                Label("继续复习全部卡片", systemImage: "rectangle.stack")
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(32)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles.rectangle.stack")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("暂无可复习卡片")
                .font(.title3.weight(.semibold))
            Text("先保存一些单词卡，再回来复习。")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(32)
    }

    private func mark(_ card: SavedWordCard, result: ReviewResult) {
        store.markReview(card: card, result: result)
        showAnswer = false

        let updatedQueue = store.reviewQueue(includeFutureCards: includeFutureCards)
        if updatedQueue.isEmpty {
            currentIndex = 0
        } else if includeFutureCards {
            currentIndex = (currentIndex + 1) % updatedQueue.count
        } else {
            currentIndex = min(currentIndex, updatedQueue.count - 1)
        }
    }
}

private struct StatPill: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.headline.weight(.bold))
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(.tertiarySystemFill))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
