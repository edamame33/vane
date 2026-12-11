import Foundation
import Testing
@testable import VaneCore

@Suite struct StatsTests {
    private var utcCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private let fixedEnd: Date = {
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 5
        comps.hour = 9
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal.date(from: comps)!
    }()

    @Test func heatGridShapeAndOrder() {
        let grid = VaneStats.heatGrid(days: [:], weeks: 12, endingOn: fixedEnd, calendar: utcCalendar)
        #expect(grid.count == 12)
        #expect(grid.allSatisfy { $0.count == 7 })
        // The week containing Sat 2026-12-05 runs Mon Nov 30 … Sun Dec 6.
        #expect(grid.last?[5].key == "2026-12-05")
        #expect(grid.last?[6].key == "2026-12-06")
        // Oldest column starts 11 weeks earlier: Mon 2026-09-14.
        #expect(grid.first?.first?.key == "2026-09-14")
    }

    @Test func heatGridAggregatesAndExcludesArchived() {
        var done = Outcome(title: "Work block", state: .done)
        done.focusSeconds = 600
        let archived = Outcome(title: "Dropped", state: .archived, focusSeconds: 999)
        let days = ["2026-12-05": DayRecord(key: "2026-12-05", outcomes: [done, archived])]

        let grid = VaneStats.heatGrid(days: days, weeks: 12, endingOn: fixedEnd, calendar: utcCalendar)
        #expect(grid.last?[5].focusSeconds == 600)

        #expect(VaneStats.focusTotal(days: days, fromKey: "2026-12-01", toKey: "2026-12-31") == 600)
        #expect(VaneStats.focusTotal(days: days, fromKey: "2026-11-01", toKey: "2026-11-30") == 0)
    }
}
