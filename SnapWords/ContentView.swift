import SwiftUI

enum AppRoute: Hashable {
    case candidates
    case wordCard(String)
    case savedCard(String)
    case review
    case settings
}

struct ContentView: View {
    @EnvironmentObject private var viewModel: AppViewModel
    @State private var path: [AppRoute] = []
    @State private var isLoading = true

    var body: some View {
        ZStack {
            if isLoading {
                LoadingView()
                    .transition(.opacity)
            } else {
                NavigationStack(path: $path) {
                    HomeView(
                        savedCount: viewModel.savedCardStore.cards.count,
                        dueReviewCount: viewModel.savedCardStore.dueReviewCount,
                        recentCard: viewModel.savedCardStore.cards.first,
                        recentImageURL: viewModel.savedCardStore.cards.first.flatMap { viewModel.savedCardStore.imageURL(for: $0) },
                        onImageSelected: { image in
                            viewModel.prepareImage(image)
                            path.append(.candidates)
                        },
                        onOpenCards: {
                            path.append(.savedCardListEntry)
                        },
                        onOpenReview: {
                            path.append(.review)
                        },
                        onOpenSettings: {
                            path.append(.settings)
                        }
                    )
                    .navigationDestination(for: AppRoute.self) { route in
                        destination(for: route)
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: isLoading)
        .task {
            guard isLoading else {
                return
            }
            try? await Task.sleep(nanoseconds: 950_000_000)
            isLoading = false
        }
    }

    @ViewBuilder
    private func destination(for route: AppRoute) -> some View {
        switch route {
        case .candidates:
            CandidateSelectionView(
                viewModel: viewModel,
                onSelect: { word in
                    path.append(.wordCard(word.id))
                },
                onRetake: {
                    path.removeAll()
                }
            )
        case .wordCard(let wordId):
            if let word = viewModel.vocabularyStore.word(id: wordId) {
                WordCardView(
                    word: word,
                    image: viewModel.selectedImage,
                    speechService: viewModel.speechService,
                    saveAction: {
                        viewModel.saveCard(for: word)
                    },
                    recognitionResult: viewModel.recognitionResult(for: word),
                    wordsForCorrection: viewModel.vocabularyStore.entries,
                    confirmRecognitionAction: {
                        viewModel.confirmRecognition(for: word)
                    },
                    correctRecognitionAction: { correctedWord in
                        viewModel.correctRecognition(predictedWord: word, correctedWord: correctedWord)
                    },
                    correctedWordSelectionAction: { correctedWord in
                        if !path.isEmpty {
                            path.removeLast()
                        }
                        path.append(.wordCard(correctedWord.id))
                    }
                )
            } else {
                MissingContentView(title: "未找到单词", message: "这个词条暂时不可用。")
            }
        case .savedCard(let cardId):
            if cardId == AppRoute.savedCardListKey {
                SavedCardsView(store: viewModel.savedCardStore) { card in
                    path.append(.savedCard(card.id))
                }
            } else if let card = viewModel.savedCardStore.card(id: cardId) {
                SavedCardDetailView(
                    card: card,
                    imageURL: viewModel.savedCardStore.imageURL(for: card),
                    speechService: viewModel.speechService,
                    onDelete: {
                        viewModel.savedCardStore.delete(card)
                        if !path.isEmpty {
                            path.removeLast()
                        }
                    }
                )
            } else {
                MissingContentView(title: "未找到卡片", message: "这张单词卡可能已经被删除。")
            }
        case .review:
            ReviewView(store: viewModel.savedCardStore, speechService: viewModel.speechService)
        case .settings:
            SettingsView(store: viewModel.savedCardStore)
        }
    }
}

private extension AppRoute {
    static let savedCardListKey = "__saved_cards__"
    static let savedCardListEntry = AppRoute.savedCard(savedCardListKey)
}

private struct MissingContentView: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.title3.weight(.semibold))
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .navigationTitle(title)
    }
}
