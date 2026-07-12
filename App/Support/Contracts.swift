import UIKit
import GalleryCore

// Consumer-owned contracts. The ViewModels depend on these narrow interfaces;
// the concrete implementations in Services/ satisfy them without knowing so.
// This file is the frozen API between the delivery and data-access layers —
// do not widen it from the provider side.

/// What the view models need from the photo library.
protocol PhotoSourcing: AnyObject {
    /// Requests read-write library access. Returns true when full access is granted.
    func requestAccess() async -> Bool
    /// All image assets, mapped to domain refs. Assets without a creation date are skipped.
    func fetchAllPhotos() async -> [PhotoRef]
    /// Loads (and caches) an image sized for display. Returns nil when loading fails.
    func loadImage(id: String, targetSize: CGSize) async -> UIImage?
    /// Pre-warms the image cache for upcoming deck cards.
    func startCaching(ids: [String], targetSize: CGSize)
    func stopCaching()
    /// Performs the system batch delete (triggers the single iOS confirmation dialog).
    /// Throws AppError.deleteCancelled when the user declines, .deleteFailed otherwise.
    func performDelete(ids: [String]) async throws
    /// Estimated on-disk size of the given assets, for the "space freed" label.
    func estimatedBytes(ids: [String]) -> Int64
}

/// What the view models need for persisting review progress across launches.
/// Main-actor isolated: callers are view models and the store's state backs UI directly.
@MainActor
protocol ReviewStoring: AnyObject {
    /// IDs the user has already reviewed (kept or queued) — excluded from future decks.
    var reviewedIDs: Set<String> { get }
    /// IDs queued for deletion, in decision order.
    var pendingDeleteIDs: [String] { get }
    func record(_ decision: ReviewDecision, id: String)
    /// Reverts a decision entirely (undo in deck, restore in trash).
    func unrecord(id: String)
    /// Called after a successful system delete: clears pending state, keeps IDs reviewed.
    func finalizeDeleted(ids: [String])
}

/// Typed errors carrying a machine-readable code. Human text lives in L10n only.
enum AppError: Error, Equatable {
    case photoAccessDenied
    case deleteCancelled
    case deleteFailed

    var code: String {
        switch self {
        case .photoAccessDenied: return "photo_access_denied"
        case .deleteCancelled: return "delete_cancelled"
        case .deleteFailed: return "delete_failed"
        }
    }
}
