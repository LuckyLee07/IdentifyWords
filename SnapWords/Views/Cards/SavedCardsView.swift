import SwiftUI

struct SavedCardsView: View {
    @ObservedObject var store: SavedCardStore
    let onSelect: (SavedWordCard) -> Void

    @State private var searchText = ""

    private var filteredCards: [SavedWordCard] {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return store.cards
        }

        let query = searchText.normalizedForLookup
        return store.cards.filter {
            $0.word.normalizedForLookup.contains(query)
                || $0.translation.contains(searchText)
        }
    }

    var body: some View {
        ScrollView {
            if filteredCards.isEmpty {
                emptyState
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(filteredCards) { card in
                        SavedCardRow(card: card, imageURL: store.imageURL(for: card), onSelect: {
                            onSelect(card)
                        }, onDelete: {
                            store.delete(card)
                        })
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("我的单词卡")
        .searchable(text: $searchText, prompt: "搜索单词")
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "rectangle.stack.badge.plus")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("还没有单词卡")
                .font(.title3.weight(.semibold))
            Text("拍照识别物品，创建第一张单词卡。")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(32)
    }
}

private struct SavedCardRow: View {
    let card: SavedWordCard
    let imageURL: URL?
    let onSelect: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onSelect) {
                HStack(spacing: 12) {
                    ImagePreview(image: nil, imageURL: imageURL, height: 72)
                        .frame(width: 72)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(card.word)
                            .font(.headline)
                        Text(card.translation)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("\(card.masteryStatus.title) · \(card.reviewDueText)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
            .buttonStyle(.plain)

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.borderless)
        }
        .padding(12)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
