import SwiftUI

/// Displays a single photo as a rounded-corner card.
/// Loads the image asynchronously; shows a gray placeholder with a spinner while loading.
struct PhotoCardView: View {
    let photoID: String
    let photoSource: PhotoSourcing

    @State private var image: UIImage? = nil
    @State private var isLoading: Bool = true

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped()
                } else {
                    Color(.systemGray5)
                    if isLoading {
                        ProgressView()
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipShape(RoundedRectangle(cornerRadius: AppConstants.cardCornerRadius, style: .continuous))
        }
        .task(id: photoID) {
            isLoading = true
            image = nil
            let loaded = await photoSource.loadImage(
                id: photoID,
                targetSize: AppConstants.cardImageSize
            )
            image = loaded
            isLoading = false
        }
    }
}
