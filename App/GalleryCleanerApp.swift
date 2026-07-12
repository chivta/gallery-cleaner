import SwiftUI
import GalleryCore

// MARK: - AppContainer

/// Explicit dependency wiring. All concrete services created here once;
/// protocol-typed references handed to the view layer. No DI framework.
///
/// Conforms to ObservableObject so it can be held in @StateObject and survive
/// across view updates without being recreated.
@MainActor
final class AppContainer: ObservableObject {
    let photoSource: PhotoSourcing
    let reviewStore: ReviewStoring
    let homeViewModel: HomeViewModel

    init() {
        let store = ReviewStore()
        let source = PhotoLibraryService()
        self.reviewStore = store
        self.photoSource = source
        self.homeViewModel = HomeViewModel(photoSource: source, reviewStore: store)
    }
}

// MARK: - App entry point

@main
struct GalleryCleanerApp: App {
    @StateObject private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                HomeView(
                    viewModel: container.homeViewModel,
                    photoSource: container.photoSource,
                    reviewStore: container.reviewStore
                )
            }
        }
    }
}
