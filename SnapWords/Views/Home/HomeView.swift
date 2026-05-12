import AVFoundation
import PhotosUI
import SwiftUI
import UIKit

struct HomeView: View {
    let savedCount: Int
    let dueReviewCount: Int
    let recentCard: SavedWordCard?
    let recentImageURL: URL?
    let onImageSelected: (UIImage) -> Void
    let onOpenCards: () -> Void
    let onOpenReview: () -> Void
    let onOpenSettings: () -> Void

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var showCamera = false
    @State private var showCameraUnavailable = false
    @State private var showCameraPermissionDenied = false
    @State private var showPhotoLoadFailed = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                topBar
                heroHeader
                primaryActions
                learningLoop
                previewShowcase
                libraryActions
                if let recentCard {
                    recentCardView(recentCard)
                }
            }
            .padding(20)
        }
        .background(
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
        )
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showCamera) {
            CameraPicker { image in
                onImageSelected(image)
            }
            .ignoresSafeArea()
        }
        .alert("无法使用相机", isPresented: $showCameraUnavailable) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("当前设备不支持拍照，请使用上传照片。")
        }
        .alert("需要相机权限", isPresented: $showCameraPermissionDenied) {
            Button("取消", role: .cancel) {}
            Button("去设置") {
                openAppSettings()
            }
        } message: {
            Text("请在系统设置中允许识物学英语使用相机，然后再拍照学习。")
        }
        .alert("无法读取照片", isPresented: $showPhotoLoadFailed) {
            Button("知道了", role: .cancel) {}
            Button("去设置") {
                openAppSettings()
            }
        } message: {
            Text("请确认照片可以被读取，或在系统设置中检查照片访问权限。")
        }
        .onChange(of: selectedPhotoItem) { item in
            loadImage(from: item)
        }
    }

    private var topBar: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "camera.viewfinder")
                    .font(.headline)
                    .foregroundStyle(HomePalette.teal)
                Text("识物学英语")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(HomePalette.ink)
            }

            Spacer()

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.headline)
                    .foregroundStyle(HomePalette.ink)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.82))
                    .clipShape(Circle())
            }
            .accessibilityLabel("设置")
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroHeader: some View {
        VStack(spacing: 8) {
            Text("识物学英语")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(HomePalette.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.82)

            Text("拍一拍身边物品，认识英文单词")
                .font(.title3.weight(.semibold))
                .foregroundStyle(HomePalette.ink.opacity(0.84))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.86)
        }
        .frame(maxWidth: .infinity)
    }

    private var previewShowcase: some View {
        SnapWordsPhonePreview()
            .scaleEffect(0.84)
            .frame(width: 244, height: 450)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            .accessibilityHidden(true)
    }

    private var primaryActions: some View {
        VStack(spacing: 10) {
            Button {
                handleCameraTap()
            } label: {
                HomeActionLabel(title: "拍照学习", subtitle: "识别实物并生成单词卡", systemImage: "camera.fill", style: .primary)
            }

            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                HomeActionLabel(
                    title: isLoadingPhoto ? "正在读取照片" : "上传照片",
                    subtitle: "从相册选择已有图片",
                    systemImage: "photo.on.rectangle",
                    style: .secondary
                )
            }
            .disabled(isLoadingPhoto)
        }
    }

    private var learningLoop: some View {
        HStack(spacing: 8) {
            HomeLoopStep(title: "拍照", systemImage: "camera.viewfinder")
            HomeLoopStep(title: "识别", systemImage: "viewfinder")
            HomeLoopStep(title: "发音", systemImage: "speaker.wave.2.fill")
            HomeLoopStep(title: "复习", systemImage: "rectangle.stack.fill")
        }
        .padding(12)
        .background(Color.white.opacity(0.86))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var libraryActions: some View {
        VStack(spacing: 12) {
            Button(action: onOpenCards) {
                HStack(spacing: 12) {
                    Image(systemName: "rectangle.stack.fill")
                        .font(.title3)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("我的单词卡")
                            .font(.headline)
                        Text("已保存 \(savedCount) 张")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)

            Button(action: onOpenReview) {
                HStack(spacing: 12) {
                    Image(systemName: "sparkles.rectangle.stack")
                        .font(.title3)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("复习模式")
                            .font(.headline)
                        Text(dueReviewCount > 0 ? "今日待复习 \(dueReviewCount) 张" : "看图回忆英文单词")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private func recentCardView(_ card: SavedWordCard) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("最近学习")
                .font(.headline)
            HStack(spacing: 14) {
                ImagePreview(image: nil, imageURL: recentImageURL, height: 82)
                    .frame(width: 82)
                VStack(alignment: .leading, spacing: 6) {
                    Text(card.word)
                        .font(.title3.weight(.bold))
                    Text(card.translation)
                        .font(.body)
                        .foregroundStyle(.secondary)
                    Text(card.createdAt.snapWordsShortDate)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(14)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func loadImage(from item: PhotosPickerItem?) {
        guard let item else {
            return
        }

        isLoadingPhoto = true
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            let image = data.flatMap(UIImage.init(data:))

            await MainActor.run {
                isLoadingPhoto = false
                selectedPhotoItem = nil
                if let image {
                    onImageSelected(image)
                } else {
                    showPhotoLoadFailed = true
                }
            }
        }
    }

    private func handleCameraTap() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            showCameraUnavailable = true
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        showCamera = true
                    } else {
                        showCameraPermissionDenied = true
                    }
                }
            }
        case .denied, .restricted:
            showCameraPermissionDenied = true
        @unknown default:
            showCameraPermissionDenied = true
        }
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
            return
        }
        UIApplication.shared.open(url)
    }
}

private struct HomeActionLabel: View {
    enum Style {
        case primary
        case secondary
    }

    let title: String
    let subtitle: String
    let systemImage: String
    let style: Style

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .frame(width: 42, height: 42)
                .background(iconBackground)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(style == .primary ? Color.white.opacity(0.82) : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }

            Spacer()
            Image(systemName: "chevron.right")
                .font(.subheadline.weight(.semibold))
        }
        .foregroundStyle(style == .primary ? Color.white : HomePalette.ink)
        .padding(.horizontal, 14)
        .frame(minHeight: 64)
        .background(style == .primary ? HomePalette.teal : Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var iconBackground: Color {
        style == .primary ? Color.white.opacity(0.18) : HomePalette.sky.opacity(0.32)
    }
}

private struct HomeLoopStep: View {
    let title: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .foregroundStyle(HomePalette.teal)
                .frame(width: 30, height: 30)
                .background(HomePalette.sky.opacity(0.28))
                .clipShape(Circle())
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(HomePalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SnapWordsPhonePreview: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 42, style: .continuous)
                .fill(Color(red: 0.10, green: 0.11, blue: 0.13))
                .shadow(color: Color.black.opacity(0.18), radius: 18, x: 0, y: 12)

            RoundedRectangle(cornerRadius: 33, style: .continuous)
                .fill(Color.white)
                .padding(10)

            VStack(spacing: 10) {
                phoneStatusBar

                Text("识物学英语")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(HomePalette.ink)
                    .padding(.top, 2)

                objectScene
                wordCardSnippet
                phoneCameraAction
                phoneTabBar
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)

            VStack {
                Capsule()
                    .fill(Color(red: 0.10, green: 0.11, blue: 0.13))
                    .frame(width: 86, height: 24)
                    .padding(.top, 9)
                Spacer()
            }
        }
        .frame(width: 286, height: 536)
        .accessibilityLabel("识物学英语首页预览")
    }

    private var phoneStatusBar: some View {
        HStack {
            Text("9:41")
                .font(.caption2.weight(.bold))
            Spacer()
            HStack(spacing: 5) {
                Image(systemName: "cellularbars")
                Image(systemName: "wifi")
                Image(systemName: "battery.100")
            }
            .font(.caption2.weight(.semibold))
        }
        .foregroundStyle(HomePalette.ink)
        .padding(.top, 5)
    }

    private var objectScene: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.61, green: 0.77, blue: 0.84),
                            Color(red: 0.87, green: 0.92, blue: 0.82),
                            Color(red: 0.75, green: 0.82, blue: 0.70)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            DecorativeLearningScene()
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            ObjectTag(text: "plant", x: -88, y: -74, style: .dark)
            ObjectTag(text: "cup", x: 70, y: -48, style: .dark)
            ObjectTag(text: "book", x: -78, y: 34, style: .dark)
            ObjectTag(text: "desk", x: 76, y: 62, style: .light)
        }
        .frame(height: 190)
    }

    private var wordCardSnippet: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("cup")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(HomePalette.ink)
                Text("杯子")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(HomePalette.teal)
                Spacer()
                Image(systemName: "speaker.wave.2.fill")
                    .font(.caption)
                    .foregroundStyle(HomePalette.teal)
            }
            Text("This is a cup.")
                .font(.caption.weight(.medium))
                .foregroundStyle(HomePalette.ink)
            Text("这是一只杯子。")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .background(Color(red: 0.96, green: 0.98, blue: 1.00))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var phoneCameraAction: some View {
        HStack {
            Spacer()
            VStack(spacing: 5) {
                Image(systemName: "camera.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 46, height: 46)
                    .background(HomePalette.teal)
                    .clipShape(Circle())
                Text("拍照学习")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(HomePalette.teal)
            }
            Spacer()
        }
    }

    private var phoneTabBar: some View {
        HStack {
            PhoneTabItem(title: "词卡", systemImage: "bookmark.fill", isSelected: true)
            PhoneTabItem(title: "学习", systemImage: "graduationcap")
            PhoneTabItem(title: "复习", systemImage: "square.on.square")
            PhoneTabItem(title: "我的", systemImage: "person")
        }
        .padding(.top, 2)
    }
}

private struct DecorativeLearningScene: View {
    var body: some View {
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 26, y: 35))
                path.addCurve(to: CGPoint(x: 210, y: 18), control1: CGPoint(x: 78, y: -8), control2: CGPoint(x: 142, y: 12))
                path.addLine(to: CGPoint(x: 255, y: 92))
                path.addCurve(to: CGPoint(x: 58, y: 108), control1: CGPoint(x: 170, y: 72), control2: CGPoint(x: 118, y: 80))
                path.closeSubpath()
            }
            .fill(Color(red: 0.19, green: 0.38, blue: 0.32).opacity(0.42))

            Circle()
                .fill(Color.white.opacity(0.48))
                .frame(width: 92, height: 92)
                .offset(x: -58, y: -28)

            ForEach(0..<5) { index in
                Capsule()
                    .fill(Color.white.opacity(0.26))
                    .frame(width: 12, height: 150)
                    .rotationEffect(.degrees(Double(index * 10 - 18)))
                    .offset(x: CGFloat(index * 28 - 54), y: 22)
            }

            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Color(red: 0.50, green: 0.42, blue: 0.34).opacity(0.70))
                .frame(width: 110, height: 42)
                .offset(x: 20, y: 70)

            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Color(red: 0.86, green: 0.91, blue: 0.95))
                .frame(width: 42, height: 52)
                .offset(x: -62, y: 56)

            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(red: 0.94, green: 0.96, blue: 0.95))
                .frame(width: 34, height: 42)
                .offset(x: 74, y: 48)
        }
    }
}

private struct ObjectTag: View {
    enum Style {
        case dark
        case light
    }

    let text: String
    let x: CGFloat
    let y: CGFloat
    let style: Style

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(style == .dark ? Color.white : HomePalette.teal)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(style == .dark ? Color.black.opacity(0.62) : Color.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .offset(x: x, y: y)
    }
}

private struct PhoneTabItem: View {
    let title: String
    let systemImage: String
    var isSelected = false

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: systemImage)
                .font(.caption)
            Text(title)
                .font(.caption2.weight(.medium))
        }
        .foregroundStyle(isSelected ? HomePalette.teal : Color.gray.opacity(0.78))
        .frame(maxWidth: .infinity)
    }
}

private enum HomePalette {
    static let ink = Color(red: 0.07, green: 0.13, blue: 0.18)
    static let teal = Color(red: 0.06, green: 0.52, blue: 0.58)
    static let sky = Color(red: 0.39, green: 0.73, blue: 0.95)
}
