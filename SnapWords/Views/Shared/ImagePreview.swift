import SwiftUI
import UIKit

struct ImagePreview: View {
    let image: UIImage?
    let imageURL: URL?
    var height: CGFloat

    init(image: UIImage?, imageURL: URL?, height: CGFloat) {
        self.image = image
        self.imageURL = imageURL
        self.height = height
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if let imageURL, let loadedImage = UIImage(contentsOfFile: imageURL.path) {
                Image(uiImage: loadedImage)
                    .resizable()
                    .scaledToFill()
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
        .accessibilityHidden(true)
    }
}
