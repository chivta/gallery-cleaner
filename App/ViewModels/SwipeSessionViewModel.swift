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

        let reviewed = reviewStore.reviewedIDs
        self.deck = month.moments.filter { moment in
            moment.photos.contains(where: { !reviewed.contains($0.id) })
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

    // MARK: - Single-photo actions

    /// Records a keep decision and advances the deck.
    func keep() {
        guard let moment = current, moment.isSingle else { return }
        let photo = moment.photos[0]
        reviewStore.record(.keep, id: photo.id)
        let entry = UndoEntry(moment: moment, decisions: [(id: photo.id, decision: .keep)])
        undoStack.append(entry)
        keptCount += 1
        advance()
    }

    /// Records a delete decision and advances the deck.
    func queueDelete() {
        guard let moment = current, moment.isSingle else { return }
        let photo = moment.photos[0]
        reviewStore.record(.delete, id: photo.id)
        let entry = UndoEntry(moment: moment, decisions: [(id: photo.id, decision: .delete)])
        undoStack.append(entry)
        deletedCount += 1
        advance()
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

    // MARK: - Group card resolve actions

    /// Records .keep for all marked photos, .delete for unmarked, then advances.
    func resolveGroup() {
        guard let moment = current else { return }
        var decisions: [(id: String, decision: ReviewDecision)] = []
        for photo in moment.photos {
            let decision: ReviewDecision = keepMarks.contains(photo.id) ? .keep : .delete
            reviewStore.record(decision, id: photo.id)
            decisions.append((id: photo.id, decision: decision))
        }
        let kept = decisions.filter { $0.decision == .keep }.count
        let deleted = decisions.filter { $0.decision == .delete }.count
        keptCount += kept
        deletedCount += deleted
        undoStack.append(UndoEntry(moment: moment, decisions: decisions))
        advance()
    }

    /// Records .keep for all photos in the current group, then advances.
    func keepAll() {
        guard let moment = current else { return }
        var decisions: [(id: String, decision: ReviewDecision)] = []
        for photo in moment.photos {
            reviewStore.record(.keep, id: photo.id)
            decisions.append((id: photo.id, decision: .keep))
        }
        keptCount += moment.count
        undoStack.append(UndoEntry(moment: moment, decisions: decisions))
        advance()
    }

    /// Records .delete for all photos in the current group, then advances.
    func deleteAll() {
        guard let moment = current else { return }
        var decisions: [(id: String, decision: ReviewDecision)] = []
        for photo in moment.photos {
            reviewStore.record(.delete, id: photo.id)
            decisions.append((id: photo.id, decision: .delete))
        }
        deletedCount += moment.count
        undoStack.append(UndoEntry(moment: moment, decisions: decisions))
        advance()
    }

    // MARK: - Undo

    /// Reverts the last action: unrecords all decisions, steps back in the deck.
    func undo() {
        guard let entry = undoStack.popLast() else { return }
        for item in entry.decisions {
            reviewStore.unrecord(id: item.id)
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
