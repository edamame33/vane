import Foundation

public struct HeatCell: Sendable, Equatable {
    public let key: String // yyyy-MM-dd
    public let focusSeconds: Int

    public init(key: String, focusSeconds: Int) {
        self.key = key
        self.focusSeconds = focusSeconds
    }
}

public enum VaneStats {
    /// GitHub-style heat grid: columns of weeks oldest → newest, each column Monday-first.
    /// Focus seconds exclude let-go (archived) outcomes so the grid matches what the app shows.
    public static func heatGrid(
        days: [String: DayRecord],
        weeks: Int,
        endingOn end: Date,
        calendar: Calendar
    ) -> [[HeatCell]] {
        var cal = calendar
        cal.firstWeekday = 2 // Monday

        let endStart = cal.startOfDay(for: end)
        let weekday = cal.component(.weekday, from: endStart) // 1 = Sun … 7 = Sat
        let offsetToMonday = (weekday + 5) % 7 // Mon = 0 … Sun = 6
        guard let mondayThisWeek = cal.date(byAdding: .day, value: -offsetToMonday, to: endStart) else {
            return []
        }

        var columns: [[HeatCell]] = []
        for weekOffset in stride(from: weeks - 1, through: 0, by: -1) {
            guard let monday = cal.date(byAdding: .day, value: -7 * weekOffset, to: mondayThisWeek) else { continue }
            var column: [HeatCell] = []
            for dayOffset in 0..<7 {
                guard let date = cal.date(byAdding: .day, value: dayOffset, to: monday) else { continue }
                let key = VaneStore.key(for: date, calendar: cal)
                let focus = days[key]?.outcomes
                    .filter { $0.state != .archived }
                    .reduce(0) { $0 + $1.focusSeconds } ?? 0
                column.append(HeatCell(key: key, focusSeconds: focus))
            }
            columns.append(column)
        }
        return columns
    }

    /// Total focus logged within an inclusive key range (ISO day keys compare lexicographically).
    public static func focusTotal(days: [String: DayRecord], fromKey: String, toKey: String) -> Int {
        days
            .filter { $0.key >= fromKey && $0.key <= toKey }
            .values
            .reduce(0) { sum, record in
                sum + record.outcomes
                    .filter { $0.state != .archived }
                    .reduce(0) { $0 + $1.focusSeconds }
            }
    }
}
