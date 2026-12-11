import Foundation
import Testing
@testable import VaneCore

private func makeStore(now: @escaping () -> Date = Date.init) -> VaneStore {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("vane-tests-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return VaneStore(path: dir.appendingPathComponent("store.json"), calendar: calendar, now: now)
}

private let fixedNow: Date = {
    var components = DateComponents()
    components.year = 2026
    components.month = 12
    components.day = 5
    components.hour = 9
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar.date(from: components)!
}()

@Suite struct StoreTests {
    @Test func ensureTodayCreatesEmptyDay() {
        let store = makeStore(now: { fixedNow })
        let day = store.ensureToday()
        #expect(day.mission.isEmpty)
        #expect(day.outcomes.isEmpty)
        #expect(day.key == "2026-12-05")
    }

    @Test func missionAddToggleEdit() {
        let store = makeStore(now: { fixedNow })
        store.updateToday { $0.mission = "Ship the wake brief" }
        store.updateToday { $0.outcomes.append(Outcome(title: "Write tests")) }

        let id = store.day("2026-12-05")!.outcomes[0].id
        store.updateToday { record in
            if let index = record.outcomes.firstIndex(where: { $0.id == id }) {
                record.outcomes[index].title = "Write green tests"
                record.outcomes[index].state = .done
            }
        }

        let day = store.day("2026-12-05")!
        #expect(day.mission == "Ship the wake brief")
        #expect(day.outcomes[0].title == "Write green tests")
        #expect(day.outcomes[0].state == .done)
    }

    @Test func persistsAcrossInstances() {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("vane-persist-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("store.json")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!

        let first = VaneStore(path: url, calendar: calendar, now: { fixedNow })
        first.updateToday { $0.mission = "Persist me" }
        first.updateToday { $0.outcomes.append(Outcome(title: "Row")) }

        let second = VaneStore(path: url, calendar: calendar, now: { fixedNow })
        #expect(second.day("2026-12-05")?.mission == "Persist me")
        #expect(second.day("2026-12-05")?.outcomes.count == 1)
    }

    @Test func leftoversRespectWindowAndState() {
        let store = makeStore(now: { fixedNow })
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!

        // 2 days ago: one pending (in), one done (out)
        let twoDaysAgo = VaneStore.key(for: calendar.date(byAdding: .day, value: -2, to: fixedNow)!, calendar: calendar)
        store.put(DayRecord(key: twoDaysAgo, outcomes: [
            Outcome(title: "Reply to Anna"),
            Outcome(title: "Already done", state: .done),
        ]))
        // Yesterday: archived (out)
        let yesterday = VaneStore.key(for: calendar.date(byAdding: .day, value: -1, to: fixedNow)!, calendar: calendar)
        store.put(DayRecord(key: yesterday, outcomes: [
            Outcome(title: "Let go item", state: .archived),
        ]))
        // 10 days ago: outside the window
        let old = VaneStore.key(for: calendar.date(byAdding: .day, value: -10, to: fixedNow)!, calendar: calendar)
        store.put(DayRecord(key: old, outcomes: [Outcome(title: "Ancient")]))
        // today: never a leftover
        store.updateToday { $0.outcomes.append(Outcome(title: "Today item")) }

        let items = store.leftovers()
        #expect(items.count == 1)
        #expect(items[0].outcome.title == "Reply to Anna")
    }

    @Test func promoteMovesToTopUrgent() {
        let store = makeStore(now: { fixedNow })
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let yesterday = VaneStore.key(for: calendar.date(byAdding: .day, value: -1, to: fixedNow)!, calendar: calendar)

        store.updateToday { $0.outcomes.append(Outcome(title: "Planned")) }
        store.put(DayRecord(key: yesterday, outcomes: [Outcome(title: "Leftover")]))

        let leftover = store.leftovers().first { $0.outcome.title == "Leftover" }!
        store.promote(leftover)

        let today = store.day("2026-12-05")!
        #expect(today.outcomes.first?.title == "Leftover")
        #expect(today.outcomes.first?.urgent == true)
        #expect(today.outcomes.first?.carriedFrom == yesterday)
        #expect(store.leftovers().isEmpty)
        #expect(store.day(yesterday)?.outcomes.isEmpty == true)
    }

    @Test func letGoArchivesAndHides() {
        let store = makeStore(now: { fixedNow })
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let yesterday = VaneStore.key(for: calendar.date(byAdding: .day, value: -1, to: fixedNow)!, calendar: calendar)

        store.put(DayRecord(key: yesterday, outcomes: [Outcome(title: "Drop me")]))
        let leftover = store.leftovers().first!
        store.letGo(leftover)

        #expect(store.leftovers().isEmpty)
        #expect(store.day(yesterday)?.outcomes.first?.state == .archived)
    }

    @Test func keyRespectsCalendarTimeZone() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        var components = DateComponents()
        components.year = 2026
        components.month = 12
        components.day = 5
        components.hour = 23
        components.minute = 30
        let lateNight = calendar.date(from: components)!
        // Would be 2026-12-06 under Asia/Jakarta; must stay 2026-12-05 under the UTC calendar.
        #expect(VaneStore.key(for: lateNight, calendar: calendar) == "2026-12-05")
    }

    @Test func corruptStoreIsQuarantinedAndSavesBlocked() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("vane-corrupt-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("store.json")
        try Data("not json {{{".utf8).write(to: url)

        let store = VaneStore(path: url)
        #expect(store.loadFailure != nil)
        store.updateToday { $0.mission = "must not overwrite" }

        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(files.contains { $0.hasPrefix("store.corrupt-") })
        #expect(!files.contains("store.json"))
    }

    @Test func promoteGuardsAgainstArchivedAndDuplicates() {
        let store = makeStore(now: { fixedNow })
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let yesterday = VaneStore.key(for: calendar.date(byAdding: .day, value: -1, to: fixedNow)!, calendar: calendar)

        let archived = Outcome(title: "Already dropped", state: .archived)
        let pending = Outcome(title: "Real leftover")
        store.put(DayRecord(key: yesterday, outcomes: [archived, pending]))

        // Stale snapshot of an archived item must not resurrect.
        store.promote(VaneStore.Leftover(dayKey: yesterday, outcome: archived))
        #expect((store.day("2026-12-05")?.outcomes ?? []).isEmpty)

        // Double promote must not duplicate.
        let leftover = store.leftovers().first!
        store.promote(leftover)
        store.promote(VaneStore.Leftover(dayKey: leftover.dayKey, outcome: leftover.outcome))
        #expect(store.day("2026-12-05")?.outcomes.count == 1)
        #expect(store.day("2026-12-05")?.outcomes.first?.urgent == true)
    }

    @Test func revertDoneTurnsItIntoLeftover() {
        let store = makeStore(now: { fixedNow })
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let yesterday = VaneStore.key(for: calendar.date(byAdding: .day, value: -1, to: fixedNow)!, calendar: calendar)

        let done = Outcome(title: "Reopen me", state: .done)
        store.put(DayRecord(key: yesterday, outcomes: [done]))
        #expect(store.leftovers().isEmpty)

        store.setOutcomeState(dayKey: yesterday, id: done.id, state: .pending)
        #expect(store.leftovers().contains { $0.outcome.id == done.id })
    }

    @Test func archiveDaysSortedNewestFirstAndSkipsEmpty() {
        let store = makeStore(now: { fixedNow })
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let day1 = VaneStore.key(for: calendar.date(byAdding: .day, value: -1, to: fixedNow)!, calendar: calendar)
        let day2 = VaneStore.key(for: calendar.date(byAdding: .day, value: -2, to: fixedNow)!, calendar: calendar)
        let day3 = VaneStore.key(for: calendar.date(byAdding: .day, value: -3, to: fixedNow)!, calendar: calendar)

        store.put(DayRecord(key: day2, outcomes: [Outcome(title: "Old task", state: .done)]))
        store.put(DayRecord(key: day3, mission: "Empty throughout"))
        store.put(DayRecord(key: day1)) // empty day — must be skipped

        let days = store.archiveDays().map(\.key)
        #expect(days == [day2, day3])
    }

    @Test func timerAccumulatesAcrossStopAndRestart() {
        let t0 = fixedNow
        var outcome = Outcome(title: "Timed")
        outcome.startTimer(at: t0)
        #expect(outcome.elapsed(now: t0.addingTimeInterval(90)) == 90)

        outcome.stopTimer(at: t0.addingTimeInterval(90))
        #expect(outcome.focusSeconds == 90)
        #expect(!outcome.isTimerRunning)

        // Restarting continues the log — it never resets.
        outcome.startTimer(at: t0.addingTimeInterval(300))
        outcome.stopTimer(at: t0.addingTimeInterval(330))
        #expect(outcome.focusSeconds == 120)
    }

    @Test func legacyStoreWithoutTimerFieldDecodes() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("vane-legacy-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("store.json")
        let store = VaneStore(path: url, now: { fixedNow })
        store.updateToday {
            var running = Outcome(title: "Running")
            running.startTimer(at: fixedNow)
            $0.outcomes.append(running)
            $0.outcomes.append(Outcome(title: "Old", focusSeconds: 30))
        }

        // Simulate a pre-timer store file: strip timerStartedAt from the JSON.
        var object = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        var days = object["days"] as! [String: Any]
        var day = days["2026-12-05"] as! [String: Any]
        var outcomes = day["outcomes"] as! [[String: Any]]
        for index in outcomes.indices { outcomes[index].removeValue(forKey: "timerStartedAt") }
        day["outcomes"] = outcomes
        days["2026-12-05"] = day
        object["days"] = days
        let legacyURL = dir.appendingPathComponent("legacy.json")
        try JSONSerialization.data(withJSONObject: object).write(to: legacyURL)

        // Old files must load losslessly in the new build.
        let reopened = VaneStore(path: legacyURL, now: { fixedNow })
        #expect(reopened.loadFailure == nil)
        #expect(reopened.day("2026-12-05")?.outcomes.count == 2)
        #expect(reopened.day("2026-12-05")?.outcomes.first?.timerStartedAt == nil)
        #expect(reopened.day("2026-12-05")?.outcomes.first?.focusSeconds == 0)
    }
}
