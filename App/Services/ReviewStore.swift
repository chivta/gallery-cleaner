import Foundation
import Observation
import GalleryCore

// MARK: - Constants

private enum StorageConstants {
    static let appSupportDirectory: FileManager.SearchPathDirectory = .applicationSupportDirectory
    static let bundleDirectory = "GalleryCleaner"
    static let fileName = "review-state.json"
}

// MARK: - Codable snapshot

/// The on-disk representation of review state. Decoupled from the live struct
/// so serialization concerns stay here and don't leak into the protocol surface.
private struct ReviewSnapshot: Codable {
    var reviewedIDs: [String]       // stored as array for stable JSON; loaded into Set
    var pendingDeleteIDs: [String]  // ordered, no duplicates
}

// MARK: - ReviewStore

/// Persists review state as JSON at Application Support/GalleryCleaner/review-state.json.
/// Marked @MainActor because view models call it from the main actor. Disk writes are
/// small JSON, acceptable on main for a personal app.
/// @Observable so views reading pendingDeleteIDs/reviewedIDs refresh on mutation.
@Observable
@MainActor
final class ReviewStore: ReviewStoring {

    // MARK: - ReviewStoring

    private(set) var reviewedIDs: Set<String> = []
    private(set) var pendingDeleteIDs: [String] = []

    // MARK: - Private state

    private let storeURL: URL

    // MARK: - Init

    init() {
        // Build the file URL once; create the directory if needed.
        let base = FileManager.default.urls(
            for: StorageConstants.appSupportDirectory,
            in: .userDomainMask
        ).first!
        let dir = base.appendingPathComponent(StorageConstants.bundleDirectory, isDirectory: true)
        storeURL = dir.appendingPathComponent(StorageConstants.fileName)

        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            Log.error("ReviewStore: failed to create storage directory", error: error)
        }

        load()
    }

    // MARK: - ReviewStoring mutations

    func record(_ decision: ReviewDecision, id: String) {
        reviewedIDs.insert(id)
        if decision == .delete, !pendingDeleteIDs.contains(id) {
            pendingDeleteIDs.append(id)
        }
        save()
    }

    func unrecord(id: String) {
        reviewedIDs.remove(id)
        pendingDeleteIDs.removeAll { $0 == id }
        save()
    }

    func finalizeDeleted(ids: [String]) {
        let removed = Set(ids)
        // Keep IDs in reviewedIDs (spec requirement); only clear them from pendingDeleteIDs.
        pendingDeleteIDs.removeAll { removed.contains($0) }
        save()
    }

    // MARK: - Persistence

    private func load() {
        guard FileManager.default.fileExists(atPath: storeURL.path) else {
            Log.debug("ReviewStore: no persisted state found, starting fresh")
            return
        }

        do {
            let data = try Data(contentsOf: storeURL)
            let snapshot = try JSONDecoder().decode(ReviewSnapshot.self, from: data)
            reviewedIDs = Set(snapshot.reviewedIDs)
            pendingDeleteIDs = snapshot.pendingDeleteIDs
            Log.info("ReviewStore: loaded persisted state", [
                "reviewed": reviewedIDs.count,
                "pendingDelete": pendingDeleteIDs.count
            ])
        } catch {
            Log.error("ReviewStore: corrupt state file, resetting to empty", error: error, [
                "path": storeURL.path
            ])
            reviewedIDs = []
            pendingDeleteIDs = []
        }
    }

    private func save() {
        let snapshot = ReviewSnapshot(
            reviewedIDs: Array(reviewedIDs),
            pendingDeleteIDs: pendingDeleteIDs
        )

        do {
            let data = try JSONEncoder().encode(snapshot)
            // Atomic write: write to a temp file then replace, preventing partial writes.
            try data.write(to: storeURL, options: .atomic)
        } catch {
            Log.error("ReviewStore: failed to persist state", error: error)
        }
    }
}
