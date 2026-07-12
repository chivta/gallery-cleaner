import Foundation

/// A reference to one photo in the user's library.
/// `id` is the PHAsset localIdentifier; the domain layer never touches PhotoKit itself.
public struct PhotoRef: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let creationDate: Date
    public let pixelWidth: Int
    public let pixelHeight: Int

    public init(id: String, creationDate: Date, pixelWidth: Int = 0, pixelHeight: Int = 0) {
        self.id = id
        self.creationDate = creationDate
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
    }
}

/// Photos taken in one burst-like moment (consecutive gaps < `CoreConstants.momentThreshold`).
/// A single standalone photo is a moment of count 1.
public struct MomentGroup: Identifiable, Hashable, Sendable {
    /// Sorted ascending by `creationDate`. Never empty.
    public let photos: [PhotoRef]

    public var id: String { photos[0].id }
    public var startDate: Date { photos[0].creationDate }
    public var count: Int { photos.count }
    public var isSingle: Bool { photos.count == 1 }

    public init(photos: [PhotoRef]) {
        precondition(!photos.isEmpty, "MomentGroup requires at least one photo")
        self.photos = photos
    }
}

/// All moments of one calendar day, ascending by time.
public struct DayGroup: Identifiable, Hashable, Sendable {
    /// Start of day in the calendar used for grouping.
    public let date: Date
    public let moments: [MomentGroup]

    public var id: Date { date }
    public var photoCount: Int { moments.reduce(0) { $0 + $1.count } }

    public init(date: Date, moments: [MomentGroup]) {
        self.date = date
        self.moments = moments
    }
}

/// All days of one calendar month, ascending by date.
public struct MonthPeriod: Identifiable, Hashable, Sendable {
    public let year: Int
    /// 1...12
    public let month: Int
    /// First day of the month in the grouping calendar (for display formatting).
    public let firstDate: Date
    public let days: [DayGroup]

    public var id: String { "\(year)-\(month)" }
    public var photoCount: Int { days.reduce(0) { $0 + $1.photoCount } }
    /// All moments of the month in chronological order — the swipe-session deck.
    public var moments: [MomentGroup] { days.flatMap(\.moments) }

    public init(year: Int, month: Int, firstDate: Date, days: [DayGroup]) {
        self.year = year
        self.month = month
        self.firstDate = firstDate
        self.days = days
    }
}

/// Outcome of reviewing one photo.
public enum ReviewDecision: String, Codable, Sendable {
    case keep
    case delete
}
