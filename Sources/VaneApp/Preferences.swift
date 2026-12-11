import AppKit
import Foundation
import Observation
import SwiftUI
import VaneCore

extension Notification.Name {
    static let vanePreferencesChanged = Notification.Name("VanePreferencesChanged")
}

enum AppearancePreference: String, CaseIterable, Codable {
    case system
    case light
    case dark

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

enum LanguagePreference: String, CaseIterable, Codable {
    case system
    case english
    case indonesian
    case chinese = "zh-hans"
    case japanese = "ja"
    case spanish = "es"
}

/// The one sanctioned place color may enter Vane: the focus strip (and its
/// month-cell tints) in the archive. Graphite keeps the all-monochrome law.
enum StripColor: String, CaseIterable, Codable {
    case graphite
    case ember
    case moss
    case ocean
    case rose

    var hex: UInt32? {
        switch self {
        case .graphite: return nil
        case .ember: return 0xFFA43E
        case .moss: return 0x8FD15C
        case .ocean: return 0x58A6FF
        case .rose: return 0xF06C8E
        }
    }

    var color: Color {
        guard let hex else { return .primary }
        return Color(hex: hex)
    }

    /// Light appearance needs darker variants: the same hue family, made readable on
    /// a white-ish panel (amber-on-white is ~1.9:1 otherwise).
    func color(for scheme: ColorScheme) -> Color {
        guard scheme != .dark else { return color }
        switch self {
        case .graphite: return .primary
        case .ember: return Color(hex: 0xC47400)
        case .moss: return Color(hex: 0x5B7D2E)
        case .ocean: return Color(hex: 0x1F6FD1)
        case .rose: return Color(hex: 0xC23157)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1
        )
    }
}

@Observable
final class Preferences {
    static let shared = Preferences()

    var appearance: AppearancePreference { didSet { save() } }
    var dateStyle: DateStylePref { didSet { save() } }
    var durationStyle: DurationStylePref { didSet { save() } }
    var language: LanguagePreference { didSet { save() } }
    var focusTargetHours: Int { didSet { save() } }
    var stripColor: StripColor { didSet { save() } }

    @ObservationIgnored private let url: URL

    private struct Stored: Codable {
        var appearance: AppearancePreference
        var dateStyle: DateStylePref
        var durationStyle: DurationStylePref
        var language: LanguagePreference
        var focusTargetHours: Int? // added later — optional so older prefs files still decode
        var stripColor: StripColor? // added later — optional so older prefs files still decode
    }

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Vane", isDirectory: true)
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        url = support.appendingPathComponent("preferences.json")

        if let data = try? Data(contentsOf: url),
           let stored = try? JSONDecoder().decode(Stored.self, from: data) {
            appearance = stored.appearance
            dateStyle = stored.dateStyle
            durationStyle = stored.durationStyle
            language = stored.language
            focusTargetHours = stored.focusTargetHours ?? 6
            stripColor = stored.stripColor ?? .graphite
        } else {
            appearance = .system
            dateStyle = .weekday
            durationStyle = .clock
            language = .system
            focusTargetHours = 6
            stripColor = .graphite
        }
    }

    /// The language actually used — System follows the Mac's preferred languages.
    var effectiveLanguage: LanguagePreference {
        guard language == .system else { return language }
        let preferred = (Locale.preferredLanguages.first ?? "en").lowercased()
        if preferred.hasPrefix("id") { return .indonesian }
        if preferred.hasPrefix("zh") { return .chinese }
        if preferred.hasPrefix("ja") { return .japanese }
        if preferred.hasPrefix("es") { return .spanish }
        return .english
    }

    var dateLocale: Locale {
        switch effectiveLanguage {
        case .indonesian: return Locale(identifier: "id_ID")
        case .chinese: return Locale(identifier: "zh_Hans_CN")
        case .japanese: return Locale(identifier: "ja_JP")
        case .spanish: return Locale(identifier: "es_ES")
        default: return Locale(identifier: "en_US_POSIX")
        }
    }

    /// Date layouts per language — Chinese/Japanese put month/day first.
    var datePatterns: VaneFormatting.DatePatterns {
        switch effectiveLanguage {
        case .chinese:
            return .init(weekday: "M月d日 EEE", short: "M月d日", shortYear: "M月d日 yy")
        case .japanese:
            return .init(weekday: "M月d日(EEE)", short: "M月d日", shortYear: "M月d日 yy")
        default:
            return .init()
        }
    }

    /// Native names for the language picker.
    static func languageName(_ value: LanguagePreference) -> String {
        switch value {
        case .system: return L("System")
        case .english: return "English"
        case .indonesian: return "Bahasa Indonesia"
        case .chinese: return "简体中文"
        case .japanese: return "日本語"
        case .spanish: return "Español"
        }
    }

    var durationUnits: DurationUnits {
        DurationUnits(second: L("s"), minute: L("m"), hour: L("h"))
    }

    var appearanceForApply: NSAppearance? { appearance.nsAppearance }

    private func save() {
        let stored = Stored(
            appearance: appearance,
            dateStyle: dateStyle,
            durationStyle: durationStyle,
            language: language,
            focusTargetHours: focusTargetHours,
            stripColor: stripColor
        )
        if let data = try? JSONEncoder().encode(stored) {
            try? data.write(to: url)
        }
        NotificationCenter.default.post(name: .vanePreferencesChanged, object: nil)
    }
}

// MARK: - Strings

/// Localized string lookup: the key is the English text itself.
func L(_ key: String) -> String {
    Strings.text(key, language: Preferences.shared.effectiveLanguage)
}

/// Formatted localized string (template keys carry %d/%@).
func LF(_ key: String, _ args: CVarArg...) -> String {
    String(format: L(key), arguments: args)
}

enum Strings {
    static func text(_ key: String, language: LanguagePreference) -> String {
        switch language {
        case .indonesian: return indonesian[key] ?? key
        case .chinese: return chinese[key] ?? key
        case .japanese: return japanese[key] ?? key
        case .spanish: return spanish[key] ?? key
        default: return key
        }
    }

    static let chinese: [String: String] = [
        // Panel
        "TODAY": "今天",
        "ARCHIVE": "归档",
        "Browse past days": "查看过去的日期",
        "Back to today": "回到今天",
        "What is today for?": "今天要做什么？",
        "LEFT OVER": "遗留",
        "Urgent": "紧急",
        "Remove urgency": "取消紧急",
        "Type the day's mission above — one sentence is enough.": "在上方写下今天的任务——一句话就够了。",
        "Add outcomes below it; each one gets a focus timer.": "在下方添加成果；每一项都有专注计时器。",
        "Anything unfinished comes back tomorrow, in the shelf.": "未完成的会明天回到「遗留」区。",
        "Send to top as urgent": "置顶并标为紧急",
        "Let go": "放下",
        "Mark done": "标记完成",
        "Check off": "勾选",
        "New outcome": "新成果",
        "FOCUS": "专注",
        "You've been focused for": "你已专注",
        "DONE": "已完成",
        "NOT SAVING — CHECK DISK": "未保存——请检查磁盘",
        "Nothing archived yet": "还没有归档",
        "Untitled day": "无标题的一天",
        "redo": "重做",
        "URGENT": "紧急",
        "Stop timer": "停止计时",
        "Start focus timer": "开始专注计时",
        // Menu
        "Version": "版本",
        "Open": "打开",
        "Done today": "今日完成",
        "of": "/",
        "Focus today": "今日专注",
        "Left over": "遗留",
        "None": "无",
        "1 task": "1 项",
        "%d tasks": "%d 项",
        "Launch at login": "登录时启动",
        "Settings…": "设置…",
        "Quit Vane": "退出 Vane",
        // Units
        "s": "秒",
        "m": "分",
        "h": "小时",
        // Settings
        "SETTINGS": "设置",
        "APPEARANCE": "外观",
        "FORMAT": "格式",
        "Daily target": "每日目标",
        "Strip color": "热力颜色",
        "6 MONTHS": "6 个月",
        "%dH": "%d小时",
        "LANGUAGE": "语言",
        "STARTUP": "启动",
        "System": "系统",
        "Light": "浅色",
        "Dark": "深色",
        "Date style": "日期格式",
        "Duration": "时长",
    ]

    static let japanese: [String: String] = [
        // Panel
        "TODAY": "今日",
        "ARCHIVE": "アーカイブ",
        "Browse past days": "過去の日を見る",
        "Back to today": "今日に戻る",
        "What is today for?": "今日は何のため？",
        "LEFT OVER": "持ち越し",
        "Urgent": "緊急",
        "Remove urgency": "緊急を解除",
        "Type the day's mission above — one sentence is enough.": "上に今日のミッションを書く — 一文で十分。",
        "Add outcomes below it; each one gets a focus timer.": "下に成果を追加。それぞれに集中タイマーが付きます。",
        "Anything unfinished comes back tomorrow, in the shelf.": "終わらなかったものは明日「持ち越し」に戻ります。",
        "Send to top as urgent": "緊急として最上部へ",
        "Let go": "手放す",
        "Mark done": "完了にする",
        "Check off": "チェック",
        "New outcome": "新しい成果",
        "FOCUS": "集中",
        "You've been focused for": "集中時間",
        "DONE": "完了",
        "NOT SAVING — CHECK DISK": "保存できません — ディスクを確認",
        "Nothing archived yet": "アーカイブはまだありません",
        "Untitled day": "無題の日",
        "redo": "やり直す",
        "URGENT": "緊急",
        "Stop timer": "タイマー停止",
        "Start focus timer": "集中タイマー開始",
        // Menu
        "Version": "バージョン",
        "Open": "開く",
        "Done today": "今日の完了",
        "of": "/",
        "Focus today": "今日の集中",
        "Left over": "持ち越し",
        "None": "なし",
        "1 task": "1 件",
        "%d tasks": "%d 件",
        "Launch at login": "ログイン時に起動",
        "Settings…": "設定…",
        "Quit Vane": "Vane を終了",
        // Units
        "s": "秒",
        "m": "分",
        "h": "時間",
        // Settings
        "SETTINGS": "設定",
        "APPEARANCE": "外観",
        "FORMAT": "形式",
        "Daily target": "1日の目標",
        "Strip color": "ヒートカラー",
        "6 MONTHS": "6か月",
        "%dH": "%dH",
        "LANGUAGE": "言語",
        "STARTUP": "起動",
        "System": "システム",
        "Light": "ライト",
        "Dark": "ダーク",
        "Date style": "日付形式",
        "Duration": "表示時間",
    ]

    static let spanish: [String: String] = [
        // Panel
        "TODAY": "HOY",
        "ARCHIVE": "ARCHIVO",
        "Browse past days": "Ver días anteriores",
        "Back to today": "Volver a hoy",
        "What is today for?": "¿Para qué es hoy?",
        "LEFT OVER": "PENDIENTES",
        "Urgent": "Urgente",
        "Remove urgency": "Quitar urgencia",
        "Type the day's mission above — one sentence is enough.": "Escribe la misión del día arriba — basta una frase.",
        "Add outcomes below it; each one gets a focus timer.": "Añade resultados debajo; cada uno tiene su temporizador.",
        "Anything unfinished comes back tomorrow, in the shelf.": "Lo que no termines vuelve mañana, en pendientes.",
        "Send to top as urgent": "Enviar arriba como urgente",
        "Let go": "Soltar",
        "Mark done": "Marcar hecho",
        "Check off": "Marcar",
        "New outcome": "Nuevo resultado",
        "FOCUS": "ENFOQUE",
        "You've been focused for": "Has estado enfocado durante",
        "DONE": "HECHO",
        "NOT SAVING — CHECK DISK": "NO SE GUARDA — REVISA EL DISCO",
        "Nothing archived yet": "Aún no hay archivo",
        "Untitled day": "Día sin título",
        "redo": "rehacer",
        "URGENT": "URGENTE",
        "Stop timer": "Detener temporizador",
        "Start focus timer": "Iniciar temporizador",
        // Menu
        "Version": "Versión",
        "Open": "Abrir",
        "Done today": "Hecho hoy",
        "of": "de",
        "Focus today": "Enfoque hoy",
        "Left over": "Pendientes",
        "None": "Ninguno",
        "1 task": "1 tarea",
        "%d tasks": "%d tareas",
        "Launch at login": "Abrir al iniciar sesión",
        "Settings…": "Ajustes…",
        "Quit Vane": "Salir de Vane",
        // Units
        "s": "s",
        "m": "min",
        "h": "h",
        // Settings
        "SETTINGS": "AJUSTES",
        "APPEARANCE": "APARIENCIA",
        "FORMAT": "FORMATO",
        "Daily target": "Objetivo diario",
        "Strip color": "Color del mapa",
        "6 MONTHS": "6 MESES",
        "%dH": "%dH",
        "LANGUAGE": "IDIOMA",
        "STARTUP": "INICIO",
        "System": "Sistema",
        "Light": "Claro",
        "Dark": "Oscuro",
        "Date style": "Formato de fecha",
        "Duration": "Duración",
    ]

    static let indonesian: [String: String] = [
        // Panel
        "TODAY": "HARI INI",
        "ARCHIVE": "ARSIP",
        "Browse past days": "Lihat hari sebelumnya",
        "Back to today": "Kembali ke hari ini",
        "What is today for?": "Hari ini untuk apa?",
        "LEFT OVER": "SISA",
        "Urgent": "Penting",
        "Remove urgency": "Hapus status penting",
        "Type the day's mission above — one sentence is enough.": "Tulis misi hari ini di atas — satu kalimat cukup.",
        "Add outcomes below it; each one gets a focus timer.": "Tambahkan hasil di bawahnya; masing-masing punya timer fokus.",
        "Anything unfinished comes back tomorrow, in the shelf.": "Yang belum selesai kembali besok, di rak sisa.",
        "Send to top as urgent": "Kirim ke atas sebagai penting",
        "Let go": "Lepaskan",
        "Mark done": "Tandai selesai",
        "Check off": "Centang",
        "New outcome": "Hasil baru",
        "FOCUS": "FOKUS",
        "You've been focused for": "Kamu sudah fokus selama",
        "DONE": "SELESAI",
        "NOT SAVING — CHECK DISK": "TIDAK TERSIMPAN — CEK DISK",
        "Nothing archived yet": "Belum ada arsip",
        "Untitled day": "Hari tanpa judul",
        "redo": "ulangi",
        "URGENT": "PENTING",
        "Stop timer": "Hentikan timer",
        "Start focus timer": "Mulai timer fokus",

        // Menu
        "Version": "Versi",
        "Open": "Buka",
        "Done today": "Selesai hari ini",
        "of": "dari",
        "Focus today": "Fokus hari ini",
        "Left over": "Sisa",
        "None": "Tidak ada",
        "1 task": "1 tugas",
        "%d tasks": "%d tugas",
        "Launch at login": "Jalankan saat login",
        "Settings…": "Pengaturan…",
        "Quit Vane": "Keluar dari Vane",

        // Units
        "s": "dtk",
        "m": "m",
        "h": "j",

        // Settings window
        "SETTINGS": "PENGATURAN",
        "APPEARANCE": "TAMPILAN",
        "FORMAT": "FORMAT",
        "Daily target": "Target harian",
        "Strip color": "Warna strip",
        "6 MONTHS": "6 BULAN",
        "%dH": "%dJ",
        "LANGUAGE": "BAHASA",
        "STARTUP": "SAAT LOGIN",
        "System": "Sistem",
        "Light": "Terang",
        "Dark": "Gelap",
        "Date style": "Format tanggal",
        "Duration": "Durasi",
    ]
}
