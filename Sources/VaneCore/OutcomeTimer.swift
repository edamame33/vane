import Foundation

public extension Outcome {
    /// Total focus time in seconds, including the currently running span.
    func elapsed(now: Date) -> Int {
        guard let started = timerStartedAt else { return focusSeconds }
        return focusSeconds + max(0, Int(now.timeIntervalSince(started)))
    }

    var isTimerRunning: Bool { timerStartedAt != nil }

    mutating func startTimer(at date: Date) {
        if timerStartedAt == nil { timerStartedAt = date }
    }

    /// Adds the running span to focusSeconds and clears the running state.
    /// Never resets focusSeconds — restarting a task continues the log.
    mutating func stopTimer(at date: Date) {
        guard let started = timerStartedAt else { return }
        focusSeconds += max(0, Int(date.timeIntervalSince(started)))
        timerStartedAt = nil
    }
}
