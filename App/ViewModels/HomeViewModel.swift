import Foundation
import Observation
import GalleryCore

@MainActor
@Observable
final class HomeViewModel {

    // MARK: - State machine

    enum State {
        case loading
        case permissionDenied
        case empty
        case loaded([MonthPeriod])
    }

    // MARK: - Published state

    private(set) var state: State = .loading

    // MARK: - Dependencies

    private let photoSource: PhotoSourcing
    private let reviewStore: ReviewStoring

    // MARK: - Init

    init(photoSource: PhotoSourcing, reviewStore: ReviewStoring) {
        self.photoSource = photoSource
        self.reviewStore = reviewStore
    }

    // MARK: - Derived

    /// Fraction of the month's photos currently handled: queued for deletion or
    /// kept and still inside their keep-cooldown window.
    func reviewedFraction(for month: MonthPeriod) -> Double {
        let allIDs = Set(month.moments.flatMap { $0.photos.map(\.id) })
        guard !allIDs.isEmpty else { return 0 }
        let excluded = reviewStore.excludedIDs(now: Date())
        let handledCount = allIDs.intersection(excluded).count
        return Double(handledCount) / Double(allIDs.count)
    }

    /// Total number of photos queued for deletion across all months.
    var pendingDeleteCount: Int {
        reviewStore.pendingDeleteIDs.count
    }

    // MARK: - Actions

    /// Entry point: request access, then run the full pipeline.
    func onAppear() async {
        await runPipeline()
    }

    /// Re-run the pipeline after returning from a session or trash sheet.
    func refresh() async {
        await runPipeline()
    }

    // MARK: - Private pipeline

    private func runPipeline() async {
        state = .loading

        let granted = await photoSource.requestAccess()
        guard granted else {
            Log.info("home pipeline: permission denied")
            state = .permissionDenied
            return
        }

        let photos = await photoSource.fetchAllPhotos()
        guard !photos.isEmpty else {
            Log.info("home pipeline: library empty")
            state = .empty
            return
        }

        let months = GroupingEngine.makeMonths(from: photos)
        if months.isEmpty {
            state = .empty
        } else {
            Log.info("home pipeline: loaded", ["months": months.count, "photos": photos.count])
            state = .loaded(months)
        }
    }
}
