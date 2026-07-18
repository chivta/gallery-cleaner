import Foundation
import Observation
import GalleryCore

@MainActor
@Observable
final class SwipeSessionViewModel {

    // MARK: - Undo record

    /// One atomic undo entry: the moment that was processed and every per-photo
    /// decision that was recorded as a result.
    private struct UndoEntry {
        let moment: MomentGroup
        let decisions: [(id: String, decision: ReviewDecision)]
    }

    // MARK: - Session deck

    /// Moments with at least one un-reviewed photo at session start.
    private let deck: [MomentGroup]

    // MARK: - Published state

    private(set) var currentIndex: Int = 0
    private(set) var reviewedCount: Int = 0
    private(set) var keptCount: Int = 0
    private(set) var deletedCount: Int = 0

    /// Keep-marks the user has toggled for the *current* group card.
    /// Reset whenever the current card changes.
    private(set) var keepMarks: Set<String> = []

    private var undoStack: [UndoEntry] = []

    // MARK: - Dependencies

    private let photoSource: PhotoSourcing
    private let reviewStore: ReviewStoring

    // MARK: - Init

    init(month: MonthPeriod, photoSource: PhotoSourcing, reviewStore: ReviewStoring) {
        self.photoSource = photoSource
        self.reviewStore = reviewStore

        let excluded = reviewStore.excludedIDs(now: Date())
        self.deck = month.moments.filter { moment in
            moment.photos.contains(where: { !excluded.contains($0.id) })
        }

        Log.info("session started", [
            "month": "\(month.year)-\(month.month)",
            "deckSize": self.deck.count
        ])
    }

    // MARK: - Derived

    var totalCount: Int { deck.count }

    var current: MomentGroup? {
        guard currentIndex < deck.count else { return nil }
        return deck[currentIndex]
    }

    var next: MomentGroup? {
        let nextIndex = currentIndex + 1
        guard nextIndex < deck.count else { return nil }
        return deck[nextIndex]
    }

    var progress: Double {
        guard totalCount > 0 else { return 1 }
        return Double(reviewedCount) / Double(totalCount)
    }

    var isFinished: Bool { currentIndex >= deck.count }

    var pendingDeleteIDs: [String] { reviewStore.pendingDeleteIDs }

    var canUndo: Bool { !undoStack.isEmpty }

    // MARK: - Caching lifecycle

    func startSessionCaching() {
        updatePrefetch()
    }

    func stopSessionCaching() {
        photoSource.stopCaching()
        Log.info("session caching stopped")
    }

    // MARK: - Group card toggle

    /// Toggles the keep-mark for a photo in the current group card.
    func toggleKeepMark(id: String) {
        if keepMarks.contains(id) {
            keepMarks.remove(id)
        } else {
            keepMarks.insert(id)
        }
    }

    // MARK: - Resolve (single unified action for swipes and buttons)

    /// Resolves the current card and advances the deck.
    ///
    /// - Single photo, or group with no keep-marks: the whole card gets the
    ///   swiped decision (keep all / delete all).
    /// - Group with keep-marks: the marked photos get the swiped decision and
    ///   the unmarked photos get the opposite, so the group resolves fully
    ///   either way (keep selected → delete the rest; delete selected → keep
    ///   the rest).
    func resolve(keepDirection: Bool) {
        guard let moment = current else { return }
        let applyToAll = moment.isSingle || keepMarks.isEmpty

        var decisions: [(id: String, decision: ReviewDecision)] = []
        for photo in moment.photos {
            let isMarked = keepMarks.contains(photo.id)
            let decision: ReviewDecision = applyToAll
                ? (keepDirection ? .keep : .delete)
                : (isMarked == keepDirection ? .keep : .delete)
            reviewStore.record(decision, id: photo.id)
            decisions.append((id: photo.id, decision: decision))
        }

        keptCount += decisions.filter { $0.decision == .keep }.count
        deletedCount += decisions.filter { $0.decision == .delete }.count
        undoStack.append(UndoEntry(moment: moment, decisions: decisions))
        advance()
    }

    // MARK: - Undo

    /// Reverts the last action: unrecords all decisions, steps back in the deck.
    func undo() {
        guard let entry = undoStack.popLast() else { return }
        for item in entry.decisions {
            reviewStore.unrecord(item.decision, id: item.id)
            switch item.decision {
            case .keep: keptCount = max(0, keptCount - 1)
            case .delete: deletedCount = max(0, deletedCount - 1)
            }
        }
        reviewedCount = max(0, reviewedCount - 1)
        currentIndex = max(0, currentIndex - 1)
        keepMarks = []
        updatePrefetch()
    }

    // MARK: - Private helpers

    private func advance() {
        reviewedCount += 1
        currentIndex += 1
        keepMarks = []
        updatePrefetch()

        if isFinished {
            photoSource.stopCaching()
            Log.info("session finished", [
                "kept": keptCount,
                "deleted": deletedCount
            ])
        }
    }

    private func updatePrefetch() {
        guard !isFinished else { return }
        let start = currentIndex + 1
        let end = min(start + AppConstants.deckPrefetchDepth, deck.count)
        guard start < end else { return }
        let ids = deck[start..<end].compactMap { $0.photos.first?.id }
        photoSource.startCaching(ids: ids, targetSize: AppConstants.cardImageSize)
    }
}
