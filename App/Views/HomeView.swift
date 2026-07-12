import SwiftUI
import GalleryCore

@MainActor
struct HomeView: View {
    @Bindable var viewModel: HomeViewModel
    let photoSource: PhotoSourcing
    let reviewStore: ReviewStoring

    @State private var showTrash: Bool = false
    @State private var hasLoaded: Bool = false

    // Month name formatter: "LLLL yyyy" → e.g. "January 2024" or "Січень 2024"
    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = L10n.locale.foundationLocale
        f.dateFormat = "LLLL yyyy"
        return f
    }()

    var body: some View {
        Group {
            switch viewModel.state {
            case .loading:
                loadingView
            case .permissionDenied:
                permissionDeniedView
            case .empty:
                emptyView
            case .loaded(let months):
                monthList(months: months)
            }
        }
        .navigationTitle(L10n.t(.homeTitle))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                trashToolbarButton
            }
        }
        .sheet(isPresented: $showTrash, onDismiss: {
            // The library only shrinks after a confirmed batch delete, which happens
            // in the trash sheet — refetch so month counts reflect it.
            Task { await viewModel.refresh() }
        }) {
            TrashReviewView(photoSource: photoSource, reviewStore: reviewStore)
        }
        .task {
            // Load once; reviewed percentages and the trash badge update live via
            // observation, so pop-backs from sessions don't need a refetch.
            guard !hasLoaded else { return }
            hasLoaded = true
            await viewModel.onAppear()
        }
    }

    // MARK: - Loading

    private var loadingView: some View {
        VStack(spacing: AppConstants.verticalSpacing) {
            ProgressView()
            Text(L10n.t(.loadingLibrary))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Permission denied

    private var permissionDeniedView: some View {
        ContentUnavailableView {
            Label(L10n.t(.permissionTitle), systemImage: "lock.shield")
        } description: {
            Text(L10n.t(.permissionBody))
        } actions: {
            Button(L10n.t(.openSettings)) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - Empty

    private var emptyView: some View {
        ContentUnavailableView(
            L10n.t(.emptyLibrary),
            systemImage: "photo.on.rectangle"
        )
    }

    // MARK: - Month list

    private func monthList(months: [MonthPeriod]) -> some View {
        ScrollView {
            LazyVStack(spacing: AppConstants.verticalSpacing) {
                Text(L10n.t(.homeSubtitle))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, AppConstants.horizontalPadding)

                ForEach(months) { month in
                    // Value-based link: the destination (and its session view model)
                    // is only constructed on navigation, not for every visible card.
                    NavigationLink(value: month) {
                        MonthCardView(
                            month: month,
                            reviewedFraction: viewModel.reviewedFraction(for: month),
                            photoSource: photoSource,
                            monthFormatter: Self.monthFormatter
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, AppConstants.horizontalPadding)
                }
            }
            .padding(.vertical, AppConstants.verticalSpacing)
        }
        .refreshable { await viewModel.refresh() }
        .navigationDestination(for: MonthPeriod.self) { month in
            SwipeDeckView(
                month: month,
                photoSource: photoSource,
                reviewStore: reviewStore
            )
        }
    }

    // MARK: - Toolbar trash button

    private var trashToolbarButton: some View {
        Button {
            showTrash = true
        } label: {
            TrashBadgeIcon(count: viewModel.pendingDeleteCount)
        }
    }
}

// MARK: - Month card

private struct MonthCardView: View {
    let month: MonthPeriod
    let reviewedFraction: Double
    let photoSource: PhotoSourcing
    let monthFormatter: DateFormatter

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(monthFormatter.string(from: month.firstDate).capitalized)
                        .font(.headline)

                    HStack(spacing: 8) {
                        Text(L10n.t(.photosCountFormat, month.photoCount))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Text(L10n.t(.reviewedPercentFormat, Int(reviewedFraction * 100)))
                            .font(.subheadline)
                            .foregroundStyle(reviewedFraction > 0 ? .green : .secondary)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }

            // 3-thumbnail collage from the first photos of the month
            thumbnailCollage
        }
        .padding(AppConstants.monthCardPadding)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: AppConstants.monthCardCornerRadius, style: .continuous))
    }

    private var thumbnailCollage: some View {
        let firstPhotos = month.moments.prefix(3).compactMap { $0.photos.first }
        return HStack(spacing: AppConstants.homeThumbnailSpacing) {
            ForEach(firstPhotos, id: \.id) { photo in
                HomeThumbnailView(photoID: photo.id, photoSource: photoSource)
            }
            // Fill remaining slots with placeholders so the layout is stable
            if firstPhotos.count < 3 {
                ForEach(0..<(3 - firstPhotos.count), id: \.self) { _ in
                    RoundedRectangle(cornerRadius: AppConstants.homeThumbnailCornerRadius)
                        .fill(Color(.systemGray5))
                        .frame(
                            width: AppConstants.homeThumbnailSize.width,
                            height: AppConstants.homeThumbnailSize.height
                        )
                }
            }
            Spacer()
        }
    }
}

// MARK: - Home thumbnail

private struct HomeThumbnailView: View {
    let photoID: String
    let photoSource: PhotoSourcing

    @State private var image: UIImage? = nil

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(.systemGray5)
            }
        }
        .frame(
            width: AppConstants.homeThumbnailSize.width,
            height: AppConstants.homeThumbnailSize.height
        )
        .clipShape(RoundedRectangle(cornerRadius: AppConstants.homeThumbnailCornerRadius))
        .task(id: photoID) {
            image = await photoSource.loadImage(
                id: photoID,
                targetSize: AppConstants.homeThumbnailSize
            )
        }
    }
}
