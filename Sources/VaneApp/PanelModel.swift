import Foundation
import Observation
import VaneCore

@Observable
final class PanelModel {
    let store: VaneStore
    var today: DayRecord
    var leftovers: [VaneStore.Leftover]

    /// True when the last write failed or the store could not be loaded — surfaced in the panel.
    var saveFailed = false
    /// Bumped every time the panel opens so the view can set initial focus.
    var focusRequest = 0
    /// True while the wake brief is opening — the panel focuses the mission field.
    var briefPending = false

    enum PanelMode { case today, archive }
    var mode: PanelMode = .today

    // Archive v2 — month grid + 12-week heat strip
    var displayedMonth: Date = Date()
    var selectedDayKey: String?

    var displayNow = Date()
    var tick = 0
    private var ticker: Timer?

    /// Called on structural changes (rows added/removed, shelf changes) so the panel can re-hug its content.
    var onChange: (() -> Void)?

    init(store: VaneStore) {
        self.store = store
        self.today = store.ensureToday()
        self.leftovers = store.leftovers()
        self.saveFailed = store.loadFailure != nil
    }

    func refresh() {
        today = store.ensureToday()
        leftovers = store.leftovers()
        displayNow = Date()
        updateTicker()
        onChange?()
    }

    // MARK: - Mutations
    //
    // All writes target `today.key` — the day actually shown — so a panel left open
    // across midnight never writes into a different day than the user sees.

    private func write(_ dayKey: String? = nil, _ mutate: (inout DayRecord) -> Void) {
        let ok = store.update(dayKey: dayKey ?? today.key, mutate)
        saveFailed = !ok
    }

    func setMission(_ mission: String) {
        write { $0.mission = mission }
        today.mission = mission
    }

    /// Wake brief: if today's mission is empty, carry the most recent non-empty mission forward.
    func prefillMissionFromYesterday() {
        guard today.mission.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let todayKey = store.todayKey()
        let previous = store.file.days.keys
            .filter { $0 < todayKey }
            .sorted()
            .reversed()
            .first { key in
                !(store.file.days[key]?.mission.trimmingCharacters(in: .whitespaces).isEmpty ?? true)
            }
        guard let previous, let mission = store.file.days[previous]?.mission else { return }
        setMission(mission)
    }

    @discardableResult
    func addOutcome() -> UUID {
        let outcome = Outcome()
        write { $0.outcomes.append(outcome) }
        refresh()
        return outcome.id
    }

    func rename(_ id: UUID, to title: String) {
        write { record in
            if let index = record.outcomes.firstIndex(where: { $0.id == id }) {
                record.outcomes[index].title = title
            }
        }
        if let index = today.outcomes.firstIndex(where: { $0.id == id }) {
            today.outcomes[index].title = title
        }
    }

    func toggle(_ id: UUID) {
        let now = Date()
        write { record in
            guard let index = record.outcomes.firstIndex(where: { $0.id == id }) else { return }
            if record.outcomes[index].state == .done {
                record.outcomes[index].state = .pending
            } else {
                record.outcomes[index].state = .done
                record.outcomes[index].stopTimer(at: now) // ticking a task stops its timer
            }
        }
        if let index = today.outcomes.firstIndex(where: { $0.id == id }) {
            if today.outcomes[index].state == .done {
                today.outcomes[index].state = .pending
            } else {
                today.outcomes[index].state = .done
                today.outcomes[index].stopTimer(at: now)
            }
        }
        displayNow = now
        updateTicker()
    }

    func remove(_ id: UUID) {
        write { $0.outcomes.removeAll { $0.id == id } }
        refresh()
    }

    /// Drop empty placeholder rows (called when the panel hides).
    func pruneEmptyOutcomes() {
        let hasEmpty = today.outcomes.contains { $0.title.trimmingCharacters(in: .whitespaces).isEmpty }
        guard hasEmpty else { return }
        write { record in
            record.outcomes.removeAll { $0.title.trimmingCharacters(in: .whitespaces).isEmpty }
        }
        refresh()
    }

    func promote(_ leftover: VaneStore.Leftover) {
        _ = store.promote(leftover)
        saveFailed = store.lastSaveFailed || store.loadFailure != nil
        refresh()
    }

    func letGo(_ leftover: VaneStore.Leftover) {
        _ = store.letGo(leftover)
        saveFailed = store.lastSaveFailed || store.loadFailure != nil
        refresh()
    }

    // MARK: - Focus timer

    func toggleTimer(_ id: UUID) {
        let now = Date()
        write { record in
            guard let index = record.outcomes.firstIndex(where: { $0.id == id }) else { return }
            if record.outcomes[index].isTimerRunning {
                record.outcomes[index].stopTimer(at: now)
            } else {
                record.outcomes[index].startTimer(at: now)
            }
        }
        if let index = today.outcomes.firstIndex(where: { $0.id == id }) {
            if today.outcomes[index].isTimerRunning {
                today.outcomes[index].stopTimer(at: now)
            } else {
                today.outcomes[index].startTimer(at: now)
            }
        }
        displayNow = now
        updateTicker()
    }

    /// Reads `displayNow` so views re-render once per tick while a timer runs.
    func elapsedSeconds(for outcome: Outcome) -> Int {
        outcome.elapsed(now: displayNow)
    }

    var todayFocusTotal: Int {
        today.outcomes.reduce(0) { $0 + $1.elapsed(now: displayNow) }
    }

    private func updateTicker() {
        if today.outcomes.contains(where: { $0.isTimerRunning }) {
            startTicker()
        } else {
            stopTicker()
        }
    }

    private func startTicker() {
        guard ticker == nil else { return }
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.displayNow = Date()
            self.tick += 1
            if !self.today.outcomes.contains(where: { $0.isTimerRunning }) {
                self.stopTicker()
            }
        }
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    func setUrgent(_ id: UUID, _ urgent: Bool) {
        write { record in
            if let index = record.outcomes.firstIndex(where: { $0.id == id }) {
                record.outcomes[index].urgent = urgent
            }
        }
        if let index = today.outcomes.firstIndex(where: { $0.id == id }) {
            today.outcomes[index].urgent = urgent
        }
    }

    /// Called on sleep: bank every running span so timers never count sleep hours.
    func pauseRunningTimers() {
        let now = Date()
        write { record in
            for index in record.outcomes.indices where record.outcomes[index].isTimerRunning {
                record.outcomes[index].stopTimer(at: now)
            }
        }
        for index in today.outcomes.indices {
            today.outcomes[index].stopTimer(at: now)
        }
        displayNow = now
        updateTicker()
    }

    // MARK: - Modes

    func toggleMode() {
        mode = mode == .today ? .archive : .today
        onChange?()
    }

    /// Slide-left on a done task: back to undone. Past-day items resurface as leftovers.
    func revert(dayKey: String, id: UUID) {
        _ = store.setOutcomeState(dayKey: dayKey, id: id, state: .pending)
        saveFailed = store.lastSaveFailed
        refresh()
    }

    // MARK: - Archive v2 (heat strip + month grid)

    var heat: [[HeatCell]] {
        VaneStats.heatGrid(days: store.file.days, weeks: 24, endingOn: Date(), calendar: store.calendar)
    }

    var heatTotal: Int {
        heat.flatMap { $0 }.reduce(0) { $0 + $1.focusSeconds }
    }

    struct ArchiveCell: Identifiable {
        let id: String // day key
        let key: String
        let dayNumber: Int
        let focusSeconds: Int
        let isToday: Bool
        let isSelected: Bool
    }

    private var monthPrefix: String {
        String(VaneStore.key(for: displayedMonth, calendar: store.calendar).prefix(7))
    }

    /// Monday-first rows of 7 for the displayed month; empty lead/trail cells are nil.
    var monthGrid: [[ArchiveCell?]] {
        var cal = store.calendar
        cal.firstWeekday = 2
        var comps = cal.dateComponents([.year, .month], from: displayedMonth)
        comps.day = 1
        guard let first = cal.date(from: comps),
              let range = cal.range(of: .day, in: .month, for: first) else { return [] }

        let weekdayOfFirst = cal.component(.weekday, from: first)
        let leading = (weekdayOfFirst + 5) % 7
        let todayKey = store.todayKey()
        let todayPrefix = String(todayKey.prefix(7))
        let effectiveSelection = selectedDayKey ?? (monthPrefix == todayPrefix ? todayKey : nil)

        var cells: [ArchiveCell?] = Array(repeating: nil, count: leading)
        for day in range {
            guard let date = cal.date(byAdding: .day, value: day - 1, to: first) else { continue }
            let key = VaneStore.key(for: date, calendar: cal)
            let record = store.file.days[key]
            let focus = record?.outcomes
                .filter { $0.state != .archived }
                .reduce(0) { $0 + $1.focusSeconds } ?? 0
            cells.append(ArchiveCell(
                id: key,
                key: key,
                dayNumber: day,
                focusSeconds: focus,
                isToday: key == todayKey,
                isSelected: key == effectiveSelection
            ))
        }
        while cells.count % 7 != 0 { cells.append(nil) }
        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<min($0 + 7, cells.count)]) }
    }

    /// The day whose detail block is shown: explicit selection, else today when the
    /// displayed month contains it, else the newest day with content in that month.
    var selectedArchiveDay: DayRecord? {
        let key: String?
        if let selectedDayKey {
            key = selectedDayKey
        } else if monthPrefix == String(store.todayKey().prefix(7)) {
            key = store.todayKey()
        } else {
            key = store.file.days.keys.filter { $0.hasPrefix(monthPrefix) }.sorted().last
        }
        guard let key, let record = store.file.days[key] else { return nil }
        let visible = record.outcomes.filter {
            $0.state != .archived && !$0.title.trimmingCharacters(in: .whitespaces).isEmpty
        }
        guard !record.mission.trimmingCharacters(in: .whitespaces).isEmpty || !visible.isEmpty else {
            return nil
        }
        return record
    }

    func selectDay(_ key: String) {
        selectedDayKey = selectedDayKey == key ? nil : key
        onChange?()
    }

    /// You can't browse months after the current one — there's no data there yet.
    var canStepForward: Bool {
        monthPrefix < String(store.todayKey().prefix(7))
    }

    func stepMonth(_ delta: Int) {
        guard delta <= 0 || canStepForward else { return }
        var cal = store.calendar
        cal.firstWeekday = 2
        guard let next = cal.date(byAdding: .month, value: delta, to: displayedMonth) else { return }
        displayedMonth = next
        selectedDayKey = nil
        onChange?()
    }

    // MARK: - Derived

    /// True when nothing has ever been written — the panel shows the teaching hints.
    var isFirstRun: Bool {
        store.file.days.values.allSatisfy { record in
            record.mission.trimmingCharacters(in: .whitespaces).isEmpty &&
                record.outcomes.allSatisfy { $0.title.trimmingCharacters(in: .whitespaces).isEmpty }
        }
    }

    var doneCount: Int { today.outcomes.filter { $0.state == .done }.count }
    var totalCount: Int { today.outcomes.count }
}
