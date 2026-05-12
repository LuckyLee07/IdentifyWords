import SwiftUI

struct LoadingView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.88, green: 0.93, blue: 1.00),
                    Color(red: 0.97, green: 0.95, blue: 1.00),
                    Color.white
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 22) {
                Image("AppIcon-1024")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 136, height: 136)
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .shadow(color: Color.black.opacity(0.14), radius: 18, x: 0, y: 10)

                VStack(spacing: 8) {
                    Text("识物学英语")
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .foregroundStyle(LoadingPalette.ink)
                    Text("拍照识物，轻松记单词")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(LoadingPalette.ink.opacity(0.82))
                    Text("拍照识别身边物品，生成英文单词卡")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }

                ProgressView()
                    .tint(LoadingPalette.teal)
                    .controlSize(.regular)
                    .padding(.top, 10)
            }
            .padding(32)
        }
        .accessibilityLabel("识物学英语正在加载")
    }
}

private enum LoadingPalette {
    static let ink = Color(red: 0.07, green: 0.13, blue: 0.18)
    static let teal = Color(red: 0.06, green: 0.52, blue: 0.58)
}
