import Foundation

/// Escalating cooldown for kept photos: each time the user keeps a photo it is
/// hidden from cleaning sessions for progressively longer — 1 month after the
/// first keep, 6 months after the second, 12 months from the third keep on.
public enum KeepSchedule {

    /// Cooldown tiers in months, indexed by (keepCount - 1); the last tier
    /// applies to every keep beyond it.
    public static let cooldownTiersMonths: [Int] = [1, 6, 12]

    /// Months a photo stays hidden after its `count`-th keep (count >= 1).
    public static func cooldownMonths(forKeepCount count: Int) -> Int {
        let index = max(0, min(count - 1, cooldownTiersMonths.count - 1))
        return cooldownTiersMonths[index]
    }

    /// The instant the photo becomes eligible for cleaning again.
    public static func hiddenUntil(
        lastKeptAt: Date,
        keepCount: Int,
        calendar: Calendar = .current
    ) -> Date {
        let months = cooldownMonths(forKeepCount: keepCount)
        return calendar.date(byAdding: .month, value: months, to: lastKeptAt) ?? lastKeptAt
    }

    /// True while the photo is inside its keep-cooldown window.
    public static func isHidden(
        lastKeptAt: Date,
        keepCount: Int,
        at now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        now < hiddenUntil(lastKeptAt: lastKeptAt, keepCount: keepCount, calendar: calendar)
    }
}
