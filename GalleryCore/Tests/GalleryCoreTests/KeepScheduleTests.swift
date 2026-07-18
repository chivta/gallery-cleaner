import Foundation
import Testing
@testable import GalleryCore

private let calendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

private let keptAt: Date = {
    var components = DateComponents()
    components.year = 2026
    components.month = 1
    components.day = 15
    components.hour = 12
    components.timeZone = TimeZone(identifier: "UTC")
    return calendar.date(from: components)!
}()

@Suite("KeepSchedule")
struct KeepScheduleTests {

    @Test func tierEscalation() {
        #expect(KeepSchedule.cooldownMonths(forKeepCount: 1) == 1)
        #expect(KeepSchedule.cooldownMonths(forKeepCount: 2) == 6)
        #expect(KeepSchedule.cooldownMonths(forKeepCount: 3) == 12)
    }

    @Test func countsBeyondLastTierUseLastTier() {
        #expect(KeepSchedule.cooldownMonths(forKeepCount: 4) == 12)
        #expect(KeepSchedule.cooldownMonths(forKeepCount: 10) == 12)
    }

    @Test func defensiveLowerBound() {
        // count 0 / negative should not crash and falls back to the first tier
        #expect(KeepSchedule.cooldownMonths(forKeepCount: 0) == 1)
        #expect(KeepSchedule.cooldownMonths(forKeepCount: -3) == 1)
    }

    @Test func hiddenUntilAddsCalendarMonths() {
        let until = KeepSchedule.hiddenUntil(lastKeptAt: keptAt, keepCount: 1, calendar: calendar)
        let expected = calendar.date(byAdding: .month, value: 1, to: keptAt)!
        #expect(until == expected)
    }

    @Test func hiddenInsideWindow_visibleAtBoundary() {
        let until = KeepSchedule.hiddenUntil(lastKeptAt: keptAt, keepCount: 1, calendar: calendar)
        let justBefore = until.addingTimeInterval(-1)
        #expect(KeepSchedule.isHidden(lastKeptAt: keptAt, keepCount: 1, at: justBefore, calendar: calendar))
        // Exactly at the boundary the photo becomes eligible again.
        #expect(!KeepSchedule.isHidden(lastKeptAt: keptAt, keepCount: 1, at: until, calendar: calendar))
    }

    @Test func secondKeepHidesForSixMonths() {
        let until = KeepSchedule.hiddenUntil(lastKeptAt: keptAt, keepCount: 2, calendar: calendar)
        let expected = calendar.date(byAdding: .month, value: 6, to: keptAt)!
        #expect(until == expected)
        let fiveMonthsIn = calendar.date(byAdding: .month, value: 5, to: keptAt)!
        #expect(KeepSchedule.isHidden(lastKeptAt: keptAt, keepCount: 2, at: fiveMonthsIn, calendar: calendar))
    }
}
