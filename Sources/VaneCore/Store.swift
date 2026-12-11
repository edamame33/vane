import Foundation

public final class VaneStore {
    public private(set) var file: StoreFile
    public let path: URL

    /// Non-nil when the existing store could not be read; saves are refused until resolved.
    public private(set) var loadFailure: String?
    /// True when the most recent save attempt failed (disk issues).
    public private(set) var lastSaveFailed = false

    public let calendar: Calendar
    private let now: () -> Date
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private static let currentSchemaVersion = 1

    public init(path: URL, calendar: Calendar = .current, now: @escaping () -> Date = Date.init) {
        self.path = path
        self.calendar = calendar
        self.now = now
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        if !FileManager.default.fileExists(atPath: path.path) {
            self.file = StoreFile()
            return
        }

        do {
            let data = try Data(contentsOf: path)
            let decoded = try decoder.decode(StoreFile.self, from: data)
            guard decoded.schemaVersion <= Self.currentSchemaVersion else {
                self.file = StoreFile()
                self.loadFailure = "store schema v\(decoded.schemaVersion) is newer than this build (v\(Self.currentSchemaVersion))"
                Self.quarantine(path)
                return
            }
            self.file = decoded
        } catch {
            self.file = StoreFile()
            self.loadFailure = "unreadable store: \(error)"
            Self.quarantine(path)
        }
    }

    /// Move an unreadable store aside so it can never be silently overwritten.
    private static func quarantine(_ url: URL) {
        let stamp = Int(Date().timeIntervalSince1970)
        let destination = url.deletingLastPathComponent()
            .appendingPathComponent("store.corrupt-\(stamp).json")
        try? FileManager.default.moveItem(at: url, to: destination)
    }

    // MARK: - Keys

    public static func key(for date: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    public func todayKey() -> String { Self.key(for: now(), calendar: calendar) }

    // MARK: - Days

    @discardableResult
    public func ensureToday() -> DayRecord {
        let key = todayKey()
        if file.days[key] == nil { file.days[key] = DayRecord(key: key) }
        return file.days[key]!
    }

    public func day(_ key: String) -> DayRecord? { file.days[key] }

    /// Direct write of a day record (imports, tests, seeding).
    @discardableResult
    public func put(_ record: DayRecord) -> Bool {
        file.days[record.key] = record
        return save()
    }

    /// Write into a specific day — the model always passes the day it is displaying,
    /// so edits never silently land in a different day across midnight.
    @discardableResult
    public func update(dayKey: String, _ mutate: (inout DayRecord) -> Void) -> Bool {
        var record = file.days[dayKey] ?? DayRecord(key: dayKey)
        mutate(&record)
        file.days[dayKey] = record
        return save()
    }

    @discardableResult
    public func updateToday(_ mutate: (inout DayRecord) -> Void) -> Bool {
        update(dayKey: todayKey(), mutate)
    }

    @discardableResult
    public func save() -> Bool {
        guard loadFailure == nil else {
            lastSaveFailed = true
            return false
        }
        do {
            lastSaveFailed = false
            return try writeToDisk()
        } catch {
            do {
                return try writeToDisk() // one retry
            } catch {
                NSLog("VaneStore save failed: \(error)")
                lastSaveFailed = true
                return false
            }
        }
    }

    private func writeToDisk() throws -> Bool {
        try FileManager.default.createDirectory(
            at: path.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try encoder.encode(file)
        try data.write(to: path, options: .atomic)
        return true
    }

    // MARK: - Leftovers

    public struct Leftover: Identifiable, Equatable, Sendable {
        public let dayKey: String
        public let outcome: Outcome
        public var id: UUID { outcome.id }

        public init(dayKey: String, outcome: Outcome) {
            self.dayKey = dayKey
            self.outcome = outcome
        }
    }

    public func leftovers(asOf date: Date? = nil, withinDays: Int = 7) -> [Leftover] {
        let ref = date ?? now()
        let today = Self.key(for: ref, calendar: calendar)
        let cutoffDate = calendar.date(byAdding: .day, value: -withinDays, to: ref) ?? .distantPast
        let cutoff = Self.key(for: cutoffDate, calendar: calendar)

        var items: [Leftover] = []
        for (key, record) in file.days where key < today && key >= cutoff {
            for outcome in record.outcomes
            where (outcome.state == .pending || outcome.state == .partial || outcome.state == .missed)
                && !outcome.title.trimmingCharacters(in: .whitespaces).isEmpty {
                items.append(Leftover(dayKey: key, outcome: outcome))
            }
        }
        return items.sorted { $0.dayKey > $1.dayKey }
    }

    /// Move a leftover into today: pinned first, marked urgent, carried-from kept.
    /// Re-resolves against the stored outcome and refuses stale/archived/duplicate promotions.
    @discardableResult
    public func promote(_ leftover: Leftover) -> Bool {
        let today = todayKey()
        guard var source = file.days[leftover.dayKey],
              let index = source.outcomes.firstIndex(where: { $0.id == leftover.outcome.id }),
              [OutcomeState.pending, .partial, .missed].contains(source.outcomes[index].state),
              !(file.days[today]?.outcomes.contains(where: { $0.id == leftover.outcome.id }) ?? false)
        else { return false }

        var moved = source.outcomes[index]
        source.outcomes.remove(at: index)
        file.days[leftover.dayKey] = source

        moved.urgent = true
        moved.carriedFrom = leftover.dayKey
        moved.state = .pending

        var record = file.days[today] ?? DayRecord(key: today)
        record.outcomes.insert(moved, at: 0)
        file.days[today] = record
        return save()
    }

    /// Archive a leftover so it stops resurfacing.
    @discardableResult
    public func letGo(_ leftover: Leftover) -> Bool {
        guard var source = file.days[leftover.dayKey],
              let index = source.outcomes.firstIndex(where: { $0.id == leftover.outcome.id }),
              source.outcomes[index].state != .archived
        else { return false }
        source.outcomes[index].state = .archived
        file.days[leftover.dayKey] = source
        return save()
    }

    // MARK: - Archive

    /// All days that have content, newest first (the archive view).
    public func archiveDays() -> [DayRecord] {
        file.days.values
            .filter { record in
                !record.mission.trimmingCharacters(in: .whitespaces).isEmpty
                    || record.outcomes.contains { $0.state != .archived && !$0.title.isEmpty }
            }
            .sorted { $0.key > $1.key }
    }

    /// Set one outcome's state in a specific day (archive revert / un-done).
    @discardableResult
    public func setOutcomeState(dayKey: String, id: UUID, state: OutcomeState) -> Bool {
        guard var record = file.days[dayKey],
              let index = record.outcomes.firstIndex(where: { $0.id == id }),
              record.outcomes[index].state != state
        else { return false }
        record.outcomes[index].state = state
        file.days[dayKey] = record
        return save()
    }
}
