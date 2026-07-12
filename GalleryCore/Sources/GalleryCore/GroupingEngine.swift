import Foundation

/// Pure domain-layer grouping logic. No PhotoKit, no UI, no networking.
public enum GroupingEngine {

    // MARK: - Public API

    /// Groups an unordered collection of photos into calendar months, sorted by
    /// photo count descending (most-cluttered period first). Ties in count are
    /// broken by newest `firstDate` first, so the user sees the most recent
    /// congested period before older ones of equal size.
    ///
    /// - Parameters:
    ///   - photos: Raw photo references in any order.
    ///   - calendar: The calendar used for day and month bucketing. Defaults to
    ///     the user's current calendar.
    ///   - momentThreshold: Consecutive gap (in seconds) at or above which a new
    ///     moment begins. Defaults to `CoreConstants.momentThreshold`.
    /// - Returns: An array of `MonthPeriod` values sorted by photo count
    ///   descending, or an empty array when `photos` is empty.
    public static func makeMonths(
        from photos: [PhotoRef],
        calendar: Calendar = .current,
        momentThreshold: TimeInterval = CoreConstants.momentThreshold
    ) -> [MonthPeriod] {
        guard !photos.isEmpty else { return [] }

        let sorted = photos.sorted(by: ascendingDateThenID)

        // Bucket by (year, month) → (day startOfDay) → [PhotoRef]
        var monthBuckets: [MonthKey: [DayKey: [PhotoRef]]] = [:]

        for photo in sorted {
            let components = calendar.dateComponents([.year, .month, .day], from: photo.creationDate)
            let monthKey = MonthKey(
                year: components.year ?? Self.undefinedComponent,
                month: components.month ?? Self.undefinedComponent
            )
            let dayKey = DayKey(startOfDay: calendar.startOfDay(for: photo.creationDate))

            monthBuckets[monthKey, default: [:]][dayKey, default: []].append(photo)
        }

        var periods: [MonthPeriod] = []

        for (monthKey, dayBuckets) in monthBuckets {
            var dayGroups: [DayGroup] = []

            for (dayKey, dayPhotos) in dayBuckets {
                let moments = chainIntoMoments(dayPhotos, threshold: momentThreshold)
                dayGroups.append(DayGroup(date: dayKey.startOfDay, moments: moments))
            }

            dayGroups.sort { $0.date < $1.date }

            let firstDate = firstDayOfMonth(year: monthKey.year, month: monthKey.month, calendar: calendar)
            let period = MonthPeriod(
                year: monthKey.year,
                month: monthKey.month,
                firstDate: firstDate,
                days: dayGroups
            )
            periods.append(period)
        }

        periods.sort(by: descendingCountThenNewestFirst)
        return periods
    }

    // MARK: - Private helpers

    /// Placeholder used when a calendar component is unexpectedly absent.
    private static let undefinedComponent: Int = 0

    private static func ascendingDateThenID(_ lhs: PhotoRef, _ rhs: PhotoRef) -> Bool {
        if lhs.creationDate != rhs.creationDate { return lhs.creationDate < rhs.creationDate }
        return lhs.id < rhs.id
    }

    private static func descendingCountThenNewestFirst(_ lhs: MonthPeriod, _ rhs: MonthPeriod) -> Bool {
        if lhs.photoCount != rhs.photoCount { return lhs.photoCount > rhs.photoCount }
        return lhs.firstDate > rhs.firstDate
    }

    /// Chains an already-sorted (ascending) array of photos within a single day
    /// into moments. A photo starts a new moment when its gap from the previous
    /// photo in the current chain is >= `threshold`; otherwise it extends the
    /// current moment (transitive chaining).
    private static func chainIntoMoments(_ photos: [PhotoRef], threshold: TimeInterval) -> [MomentGroup] {
        guard !photos.isEmpty else { return [] }

        var moments: [MomentGroup] = []
        var currentChain: [PhotoRef] = [photos[0]]

        for index in 1 ..< photos.count {
            let previous = photos[index - 1]
            let current = photos[index]
            let gap = current.creationDate.timeIntervalSince(previous.creationDate)

            if gap >= threshold {
                moments.append(MomentGroup(photos: currentChain))
                currentChain = [current]
            } else {
                currentChain.append(current)
            }
        }

        moments.append(MomentGroup(photos: currentChain))
        return moments
    }

    /// Returns the first instant of the given month in the given calendar.
    private static func firstDayOfMonth(year: Int, month: Int, calendar: Calendar) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        components.hour = 0
        components.minute = 0
        components.second = 0
        return calendar.date(from: components) ?? Date(timeIntervalSince1970: 0)
    }

    // MARK: - Private key types

    private struct MonthKey: Hashable {
        let year: Int
        let month: Int
    }

    private struct DayKey: Hashable {
        let startOfDay: Date
    }
}
