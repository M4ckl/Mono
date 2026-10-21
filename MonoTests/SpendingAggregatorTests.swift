import Testing
import Foundation
@testable import Mono

struct SpendingAggregatorTests {
    
    private let month = date(2026, 9, 1)
    private let entries = [
        SpendingEntry(amount: 10, date: date(2026, 9, 1)),
        SpendingEntry(amount: 20, date: date(2026, 9, 15)),
        SpendingEntry(amount: 30, date: date(2026, 9, 30, hour: 23)),
        SpendingEntry(amount: 99, date: date(2026, 10, 1, hour: 0))
    ]
    
    @Test func monthSummaryIncludesWholeLastDayOnly() {
        let summary = SpendingAggregator.monthSummary(entries: entries, month: month, calendar: calendar)
        #expect(summary.entries.count == 3)
        #expect(summary.total == 60)
    }
    
    @Test func daysOfMonthCoverEveryDay() {
        let days = SpendingAggregator.daysOfMonth(entries: entries, month: month, now: date(2026, 9, 15), calendar: calendar)
        
        #expect(days.map(\.day) == Array(1...30))
        #expect(days.reduce(0) { $0 + $1.amount } == 60)
        #expect(days.first { $0.day == 30 }?.amount == 30)
    }
    
    @Test func daysOfMonthFollowsMonthLength() {
        let february = SpendingAggregator.daysOfMonth(entries: [], month: date(2028, 2, 1), now: date(2028, 2, 1), calendar: calendar)
        #expect(february.count == 29)
    }
    
    @Test func daysOfMonthFutureFlags() {
        let days = SpendingAggregator.daysOfMonth(entries: entries, month: month, now: date(2026, 9, 15, hour: 12), calendar: calendar)
        
        #expect(days.first { $0.day == 15 }?.isFuture == false)
        #expect(days.first { $0.day == 16 }?.isFuture == true)
    }

    @Test func entriesCountOnTheDayTheyWereEnteredInTheirTimeZone() throws {
        let warsaw = try #require(TimeZone(identifier: "Europe/Warsaw"))
        let travel = [
            SpendingEntry(amount: 5, date: date(2026, 9, 14, hour: 23), timeZone: warsaw),
            SpendingEntry(amount: 7, date: date(2026, 9, 30, hour: 23), timeZone: warsaw)
        ]

        let days = SpendingAggregator.daysOfMonth(entries: travel, month: month, now: date(2026, 9, 30), calendar: calendar)
        let summary = SpendingAggregator.monthSummary(entries: travel, month: month, calendar: calendar)

        #expect(days.first { $0.day == 14 }?.amount == 0)
        #expect(days.first { $0.day == 15 }?.amount == 5)
        #expect(summary.total == 5)
    }

    @Test func westernTimeZoneShiftsEarlyMorningToThePreviousDay() throws {
        let la = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let travel = [SpendingEntry(amount: 5, date: date(2026, 10, 1, hour: 3), timeZone: la)]

        let september = SpendingAggregator.monthSummary(entries: travel, month: month, calendar: calendar)
        let october = SpendingAggregator.monthSummary(entries: travel, month: date(2026, 10, 1), calendar: calendar)

        #expect(september.total == 5)
        #expect(october.total == 0)
    }

    @Test func monthSummaryOfEmptyEntriesIsZero() {
        let summary = SpendingAggregator.monthSummary(entries: [], month: month, calendar: calendar)
        #expect(summary.total == 0 && summary.entries.isEmpty)
    }

    @Test func daysOfMonthPastMonthHasNoFutureDays() {
        let days = SpendingAggregator.daysOfMonth(entries: [], month: month, now: date(2026, 11, 5), calendar: calendar)
        #expect(days.allSatisfy { !$0.isFuture })
    }

    @Test func daysOfMonthFutureMonthIsAllFuture() {
        let days = SpendingAggregator.daysOfMonth(entries: [], month: month, now: date(2026, 8, 20), calendar: calendar)
        #expect(days.allSatisfy { $0.isFuture })
    }
}
