import Foundation
import Observation
import GalleryCore

// MARK: - Constants

private enum StorageConstants {
    static let appSupportDirectory: FileManager.SearchPathDirectory = .applicationSupportDirectory
    static let bundleDirectory = "GalleryCleaner"
    static let fileName = "review-state.json"
}

// MARK: - Codable snapshots

/// Per-photo keep history: how many times it was kept and when last.
/// `lastKeptAt == nil` means the cooldown was reverted (undo) — the photo is
/// eligible even though the count is preserved for the next escalation.
private struct KeepRecord: Codable {
    var count: Int
    var lastKeptAt: Date?
}

/// On-disk representation, current schema.
private struct ReviewSnapshot: Codable {
    var keeps: [String: KeepRecord]
    var pendingDeleteIDs: [String]  // ordered, no duplicates
}

/// Pre-cooldown schema (permanent reviewedIDs). Migrated on load: photos that
/// were kept become keep-count 1 with the cooldown starting at migration time.
private struct LegacySnapshot: Codable {
    var reviewedIDs: [String]
    var pendingDeleteIDs: [String]
}

// MARK: - ReviewStore

/// Persists review state as JSON at Application Support/GalleryCleaner/review-state.json.
/// Marked @MainActor because view models call it from the main actor. Disk writes are
/// small JSON, acceptable on main for a personal app.
/// @Observable so views reading pendingDeleteIDs/excludedIDs refresh on mutation.
@Observable
@MainActor
final class ReviewStore: ReviewStoring {

    // MARK: - State

    private(set) var pendingDeleteIDs: [String] = []
    private var keeps: [String: KeepRecord] = [:]

    private let storeURL: URL

    // MARK: - Init

    init() {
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

    // MARK: - ReviewStoring

    func excludedIDs(now: Date) -> Set<String> {
        var ids = Set(pendingDeleteIDs)
        for (id, record) in keeps {
            guard let lastKeptAt = record.lastKeptAt else { continue }
            if KeepSchedule.isHidden(lastKeptAt: lastKeptAt, keepCount: record.count, at: now) {
                ids.insert(id)
            }
        }
        return ids
    }

    func record(_ decision: ReviewDecision, id: String) {
        switch decision {
        case .keep:
            var record = keeps[id] ?? KeepRecord(count: 0, lastKeptAt: nil)
            record.count += 1
            record.lastKeptAt = Date()
            keeps[id] = record
        case .delete:
            if !pendingDeleteIDs.contains(id) {
                pendingDeleteIDs.append(id)
            }
        }
        save()
    }

    func unrecord(_ decision: ReviewDecision, id: String) {
        switch decision {
        case .keep:
            guard var record = keeps[id] else { return }
            record.count -= 1
            // The photo was deck-eligible before this keep (that's how it got
            // swiped), so reverting makes it eligible again immediately.
            record.lastKeptAt = nil
            keeps[id] = record.count > 0 ? record : nil
        case .delete:
            pendingDeleteIDs.removeAll { $0 == id }
        }
        save()
    }

    func finalizeDeleted(ids: [String]) {
        let removed = Set(ids)
        pendingDeleteIDs.removeAll { removed.contains($0) }
        // The photos no longer exist in the library; drop their keep history too.
        for id in ids {
            keeps[id] = nil
        }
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
            if let snapshot = try? JSONDecoder().decode(ReviewSnapshot.self, from: data) {
                keeps = snapshot.keeps
                pendingDeleteIDs = snapshot.pendingDeleteIDs
                Log.info("ReviewStore: loaded persisted state", [
                    "keeps": keeps.count,
                    "pendingDelete": pendingDeleteIDs.count
                ])
            } else {
                let legacy = try JSONDecoder().decode(LegacySnapshot.self, from: data)
                migrate(from: legacy)
            }
        } catch {
            Log.error("ReviewStore: corrupt state file, resetting to empty", error: error, [
                "path": storeURL.path
            ])
            keeps = [:]
            pendingDeleteIDs = []
        }
    }

    private func migrate(from legacy: LegacySnapshot) {
        pendingDeleteIDs = legacy.pendingDeleteIDs
        let pending = Set(legacy.pendingDeleteIDs)
        let migratedAt = Date()
        for id in legacy.reviewedIDs where !pending.contains(id) {
            keeps[id] = KeepRecord(count: 1, lastKeptAt: migratedAt)
        }
        Log.info("ReviewStore: migrated legacy state", [
            "keeps": keeps.count,
            "pendingDelete": pendingDeleteIDs.count
        ])
        save()
    }

    private func save() {
        let snapshot = ReviewSnapshot(
            keeps: keeps,
            pendingDeleteIDs: pendingDeleteIDs
        )

        do {
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: storeURL, options: .atomic)
        } catch {
            Log.error("ReviewStore: failed to persist state", error: error)
        }
    }
}
