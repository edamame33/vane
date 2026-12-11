import Foundation
import Testing
@testable import VaneCore

@Suite struct FormattingTests {
    @Test func dateStylesEnglish() {
        let en = Locale(identifier: "en_US_POSIX")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .weekday, locale: en) == "Sat, 5 Dec")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .short, locale: en) == "5 Dec")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .shortYear, locale: en) == "5 Dec 26")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .numeric, locale: en) == "05/12/2026")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .iso, locale: en) == "2026-12-05")
    }

    @Test func dateStylesIndonesian() {
        let id = Locale(identifier: "id_ID")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .weekday, locale: id) == "Sab, 5 Des")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .short, locale: id) == "5 Des")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .shortYear, locale: id) == "5 Des 26")
    }

    @Test func dateStylesChinese() {
        let zh = Locale(identifier: "zh_Hans_CN")
        let patterns = VaneFormatting.DatePatterns(weekday: "M月d日 EEE", short: "M月d日", shortYear: "M月d日 yy")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .weekday, locale: zh, patterns: patterns) == "12月5日 周六")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .short, locale: zh, patterns: patterns) == "12月5日")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .shortYear, locale: zh, patterns: patterns) == "12月5日 26")
    }

    @Test func dateStylesJapanese() {
        let ja = Locale(identifier: "ja_JP")
        let patterns = VaneFormatting.DatePatterns(weekday: "M月d日(EEE)", short: "M月d日", shortYear: "M月d日 yy")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .weekday, locale: ja, patterns: patterns) == "12月5日(土)")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .short, locale: ja, patterns: patterns) == "12月5日")
    }

    @Test func dateStylesSpanish() {
        let es = Locale(identifier: "es_ES")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .weekday, locale: es) == "sáb, 5 dic")
        #expect(VaneFormatting.date(key: "2026-12-05", style: .short, locale: es) == "5 dic")
    }

    @Test func durationCellTimes() {
        #expect(VaneFormatting.cellDuration(0) == "0s")
        #expect(VaneFormatting.cellDuration(42) == "42s")
        #expect(VaneFormatting.cellDuration(779) == "12m")
        #expect(VaneFormatting.cellDuration(3600) == "1h")
        #expect(VaneFormatting.cellDuration(5400) == "1h30")
        #expect(VaneFormatting.cellDuration(3611) == "1h")
        #expect(VaneFormatting.cellDuration(7322) == "2h02")
    }

    @Test func durationClock() {
        #expect(VaneFormatting.duration(0, style: .clock) == "00:00")
        #expect(VaneFormatting.duration(779, style: .clock) == "12:59")
        #expect(VaneFormatting.duration(3725, style: .clock) == "1:02:05")
    }

    @Test func durationCompactUnits() {
        let id = DurationUnits(second: "dtk", minute: "m", hour: "j")
        #expect(VaneFormatting.duration(42, style: .compact) == "42s")
        #expect(VaneFormatting.duration(42, style: .compact, units: id) == "42dtk")
        #expect(VaneFormatting.duration(779, style: .compact) == "12m")
        #expect(VaneFormatting.duration(3725, style: .compact) == "1h 02m")
        #expect(VaneFormatting.duration(3725, style: .compact, units: id) == "1j 02m")
    }
}
