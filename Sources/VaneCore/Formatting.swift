import Foundation

public enum DateStylePref: String, CaseIterable, Codable, Sendable {
    case weekday
    case short
    case shortYear = "short-year"
    case numeric
    case iso
}

public enum DurationStylePref: String, CaseIterable, Codable, Sendable {
    case clock
    case compact
}

public struct DurationUnits: Sendable {
    public var second: String
    public var minute: String
    public var hour: String

    public init(second: String = "s", minute: String = "m", hour: String = "h") {
        self.second = second
        self.minute = minute
        self.hour = hour
    }
}

public enum VaneFormatting {
    /// Per-language date layouts. Defaults are the EN/ID register.
    public struct DatePatterns: Sendable {
        public var weekday: String
        public var short: String
        public var shortYear: String

        public init(
            weekday: String = "EEE, d MMM",
            short: String = "d MMM",
            shortYear: String = "d MMM yy"
        ) {
            self.weekday = weekday
            self.short = short
            self.shortYear = shortYear
        }
    }

    /// "Sat, 5 Dec" / "5 Dec" / "5 Dec 26" / "05/12/2026" / "2026-12-05" — locale-aware month and weekday names.
    public static func date(
        key: String,
        style: DateStylePref,
        locale: Locale,
        patterns: DatePatterns = DatePatterns()
    ) -> String {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: key) else { return key }

        let formatter = DateFormatter()
        formatter.locale = locale
        switch style {
        case .weekday: formatter.dateFormat = patterns.weekday
        case .short: formatter.dateFormat = patterns.short
        case .shortYear: formatter.dateFormat = patterns.shortYear
        case .numeric: formatter.dateFormat = "dd/MM/yyyy"
        case .iso: formatter.dateFormat = "yyyy-MM-dd"
        }
        return formatter.string(from: date)
    }

    /// Tiny month-cell time: "42s" / "12m" / "1h" / "1h30" — ASCII unit letters only.
    /// Cells are 8pt metadata in a 38pt box; localized unit words (小时/時間) would overflow.
    public static func cellDuration(_ seconds: Int) -> String {
        let s = max(0, seconds)
        if s < 60 { return "\(s)s" }
        if s < 3600 { return "\(s / 60)m" }
        let hours = s / 3600
        let minutes = (s % 3600) / 60
        return minutes == 0 ? "\(hours)h" : String(format: "%dh%02d", hours, minutes)
    }

    /// "12:59" / "1:02:05" (clock) or "42s" / "12m" / "1h 02m" (compact).
    public static func duration(_ seconds: Int, style: DurationStylePref, units: DurationUnits = DurationUnits()) -> String {
        let s = max(0, seconds)
        switch style {
        case .clock:
            let hours = s / 3600
            let minutes = (s % 3600) / 60
            let secs = s % 60
            if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, secs) }
            return String(format: "%02d:%02d", minutes, secs)
        case .compact:
            if s < 60 { return "\(s)\(units.second)" }
            if s < 3600 { return "\(s / 60)\(units.minute)" }
            let hours = s / 3600
            let minutes = (s % 3600) / 60
            return String(format: "%d%@ %02d%@", hours, units.hour, minutes, units.minute)
        }
    }
}
