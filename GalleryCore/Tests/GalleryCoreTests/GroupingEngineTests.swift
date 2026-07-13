import Foundation
import Testing
@testable import GalleryCore

// MARK: - Fixed test environment

/// Gregorian calendar pinned to UTC so tests are timezone-independent.
private let fixedCalendar: Calendar = {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    return cal
}()

/// An arbitrary fixed base date: 2024-03-15 12:00:00 UTC.
private let baseDate: Date = {
    var components = DateComponents()
    components.year = 2024
    components.month = 3
    components.day = 15
    components.hour = 12
    components.minute = 0
    components.second = 0
    components.timeZone = TimeZone(identifier: "UTC")
    return fixedCalendar.date(from: components)!
}()

// MARK: - Helper

/// Builds a `PhotoRef` at `baseDate + offset` seconds with a stable id.
private func photo(offset: TimeInterval, id: String? = nil) -> PhotoRef {
    PhotoRef(
        id: id ?? "photo-\(offset)",
        creationDate: baseDate.addingTimeInterval(offset)
    )
}

/// Tests pin an explicit threshold: the scenarios below are written around 180 s
/// gaps, and the engine's chaining logic is what's under test — not the
/// production default in `CoreConstants`.
private let testMomentThreshold: TimeInterval = 180

private func makeMonths(from photos: [PhotoRef]) -> [MonthPeriod] {
    GroupingEngine.makeMonths(
        from: photos,
        calendar: fixedCalendar,
        momentThreshold: testMomentThreshold
    )
}

// MARK: - Tests

@Suite("GroupingEngine")
struct GroupingEngineTests {

    // MARK: Empty input

    @Test func emptyInput() {
        let result = makeMonths(from: [])
        #expect(result.isEmpty, "Empty input must return no months")
    }

    // MARK: Single photo

    @Test func singlePhoto_oneMonthOneDayOneMoment() {
        let result = makeMonths(from: [photo(offset: 0)])

        #expect(result.count == 1, "One photo must yield exactly one month")
        let month = result[0]
        #expect(month.days.count == 1, "One photo must yield exactly one day")
        let day = month.days[0]
        #expect(day.moments.count == 1, "One photo must yield exactly one moment")
        #expect(day.moments[0].count == 1, "The single moment must contain one photo")
    }

    // MARK: Moment chaining

    @Test func burstChaining_threePhotosJoinOneMoment() {
        // 0 s, 60 s, 120 s — each gap is 60 s < 180 s threshold
        let photos = [photo(offset: 0), photo(offset: 60), photo(offset: 120)]
        let result = makeMonths(from: photos)

        #expect(result.count == 1)
        let day = result[0].days[0]
        #expect(day.moments.count == 1, "Three photos within threshold must form one moment")
        #expect(day.moments[0].count == 3)
    }

    @Test func burstBoundary_exactThresholdStartsNewMoment() {
        // gap of exactly 180 s (== threshold) must start a new moment
        let thirdPhotoOffset = TimeInterval(120 + 180)
        let photos = [photo(offset: 0), photo(offset: 60), photo(offset: thirdPhotoOffset)]
        let result = makeMonths(from: photos)

        #expect(result.count == 1)
        let day = result[0].days[0]
        #expect(day.moments.count == 2, "Gap == threshold must split into two moments")
        #expect(day.moments[0].count == 2, "First moment contains photos at 0 s and 60 s")
        #expect(day.moments[1].count == 1, "Second moment contains the photo at 300 s")
    }

    @Test func burstBoundary_justBelowThresholdDoesNotSplit() {
        // gap of 179.9 s (< threshold) must NOT split
        let thirdPhotoOffset = TimeInterval(120) + TimeInterval(179.9)
        let photos = [photo(offset: 0), photo(offset: 120), photo(offset: thirdPhotoOffset)]
        let result = makeMonths(from: photos)

        #expect(result.count == 1)
        let day = result[0].days[0]
        #expect(day.moments.count == 1, "Gap just below threshold must not split")
        #expect(day.moments[0].count == 3)
    }

    @Test func transitiveChaining_fivePhotos170sApart_oneMoment() {
        // Each consecutive gap is 170 s < 180 s; total span is 4 × 170 = 680 s > 180 s.
        // Chaining is transitive, so all five must belong to one moment.
        let offsets: [TimeInterval] = [0, 170, 340, 510, 680]
        let photos = offsets.map { photo(offset: $0) }
        let result = makeMonths(from: photos)

        #expect(result.count == 1)
        let day = result[0].days[0]
        #expect(day.moments.count == 1, "Five photos each 170 s apart must form one moment")
        #expect(day.moments[0].count == 5)
    }

    // MARK: Day boundary

    @Test func acrossMidnight_separateDaysAndMoments() {
        // baseDate is 2024-03-15 12:00:00 UTC.
        // 11 h 59 m 30 s later = 23:59:30 (same day); 30 s after that = 00:00:00 next day.
        // The gap between the two photos is 60 s (< threshold), but they span midnight.
        let sameDayOffset: TimeInterval = 11 * 3600 + 59 * 60 + 30   // 23:59:30
        let nextDayOffset: TimeInterval = 12 * 3600                   // 00:00:00 next day

        let photos = [photo(offset: sameDayOffset, id: "day1"),
                      photo(offset: nextDayOffset, id: "day2")]
        let result = makeMonths(from: photos)

        #expect(result.count == 1, "Both photos are in the same month")
        let month = result[0]
        #expect(month.days.count == 2, "Photos across midnight must fall into separate days")
        #expect(month.days[0].moments.count == 1, "Each day must have its own moment")
        #expect(month.days[1].moments.count == 1)
    }

    @Test func momentNeverSpansCalendarDay() {
        // Even when gap < threshold, a moment must never span a calendar-day boundary.
        let sameDayOffset: TimeInterval = 11 * 3600 + 59 * 60         // 23:59:00
        let nextDayOffset: TimeInterval = 12 * 3600                   // 00:00:00 next day

        let photos = [photo(offset: sameDayOffset), photo(offset: nextDayOffset)]
        let result = makeMonths(from: photos)

        let allMoments = result.flatMap(\.moments)
        for moment in allMoments {
            #expect(moment.count == 1, "No moment should span a calendar day boundary")
        }
    }

    // MARK: Month ranking

    @Test func monthRanking_higherCountFirst() {
        // January 2024: 1 photo; February 2024: 3 photos → February must rank first.
        var jan = DateComponents()
        jan.year = 2024; jan.month = 1; jan.day = 10; jan.hour = 10
        jan.timeZone = TimeZone(identifier: "UTC")
        let janDate = fixedCalendar.date(from: jan)!

        var feb = DateComponents()
        feb.year = 2024; feb.month = 2; feb.day = 5; feb.hour = 10
        feb.timeZone = TimeZone(identifier: "UTC")
        let febDate = fixedCalendar.date(from: feb)!

        let photos = [
            PhotoRef(id: "j1", creationDate: janDate),
            PhotoRef(id: "f1", creationDate: febDate),
            PhotoRef(id: "f2", creationDate: febDate.addingTimeInterval(60)),
            PhotoRef(id: "f3", creationDate: febDate.addingTimeInterval(120)),
        ]

        let result = makeMonths(from: photos)

        #expect(result.count == 2)
        #expect(result[0].month == 2, "February (3 photos) must rank first")
        #expect(result[1].month == 1, "January (1 photo) must rank second")
    }

    @Test func monthRanking_tieBrokenByNewestFirst() {
        // Two months with equal photo counts — newer month should rank first.
        var mar = DateComponents()
        mar.year = 2024; mar.month = 3; mar.day = 1; mar.hour = 9
        mar.timeZone = TimeZone(identifier: "UTC")
        let marDate = fixedCalendar.date(from: mar)!

        var apr = DateComponents()
        apr.year = 2024; apr.month = 4; apr.day = 1; apr.hour = 9
        apr.timeZone = TimeZone(identifier: "UTC")
        let aprDate = fixedCalendar.date(from: apr)!

        let photos = [
            PhotoRef(id: "m1", creationDate: marDate),
            PhotoRef(id: "m2", creationDate: marDate.addingTimeInterval(60)),
            PhotoRef(id: "a1", creationDate: aprDate),
            PhotoRef(id: "a2", creationDate: aprDate.addingTimeInterval(60)),
        ]

        let result = makeMonths(from: photos)

        #expect(result.count == 2, "Two months must be returned")
        #expect(result[0].month == 4, "April (newer) must rank first when counts are equal")
        #expect(result[1].month == 3, "March (older) must rank second when counts are equal")
    }

    // MARK: Input ordering

    @Test func outOfOrderInput_stillGroupedCorrectly() {
        // Supply photos in reverse-chronological order; engine must sort and group correctly.
        // Sorted ascending: 0 s, 60 s, 120 s, 179 s — all consecutive gaps < 180 s threshold.
        let offsets: [TimeInterval] = [179, 120, 60, 0]   // reversed
        let photos = offsets.map { photo(offset: $0, id: "p\($0)") }
        let result = makeMonths(from: photos)

        #expect(result.count == 1)
        let day = result[0].days[0]
        // Sorted gaps: 60, 60, 59 — all strictly below threshold → one moment of 4
        #expect(day.moments.count == 1)
        #expect(day.moments[0].count == 4)
        // Verify internal order is ascending by creation date
        let dates = day.moments[0].photos.map(\.creationDate)
        #expect(dates == dates.sorted(), "Photos inside a moment must be ascending by date")
    }

    // MARK: DayGroup / MonthPeriod ordering

    @Test func daysAscendingWithinMonth() {
        var components = DateComponents()
        components.timeZone = TimeZone(identifier: "UTC")
        components.year = 2024; components.month = 5

        let days = [20, 5, 12].map { dayNum -> PhotoRef in
            components.day = dayNum; components.hour = 10
            return PhotoRef(id: "d\(dayNum)", creationDate: fixedCalendar.date(from: components)!)
        }

        let result = makeMonths(from: days)
        #expect(result.count == 1)
        let sortedDates = result[0].days.map(\.date)
        #expect(sortedDates == sortedDates.sorted(), "DayGroups must be ascending by date")
    }

    @Test func momentsAscendingWithinDay() {
        // Two moments in one day: 0 s and 400 s (gap 400 s >= 180 s threshold).
        let photos = [photo(offset: 0), photo(offset: 400)]
        let result = makeMonths(from: photos)

        let moments = result[0].days[0].moments
        #expect(moments.count == 2)
        #expect(moments[0].startDate < moments[1].startDate,
                "Moments must be in ascending chronological order within a day")
    }

    @Test func firstDate_isCalendarStartOfMonth() {
        let result = makeMonths(from: [photo(offset: 0)])
        let period = result[0]

        let components = fixedCalendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: period.firstDate
        )
        #expect(components.day == 1, "firstDate must be the first day of the month")
        #expect(components.hour == 0)
        #expect(components.minute == 0)
        #expect(components.second == 0)
    }
}
