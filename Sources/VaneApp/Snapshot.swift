import AppKit
import SwiftUI
import VaneCore

/// Offscreen snapshot harness: renders the live PanelView (seeded temp store) in dark and light.
/// Run: Vane --snapshot   (from the project root; writes into drafts/skeleton/)
enum Snapshot {
    static func renderAndExit() -> Never {
        let dir = "drafts/skeleton"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        let model = seededModel()

        render(PanelView(model: model), dir: dir, name: "panel-skeleton")
        model.toggleMode()
        render(PanelView(model: model), dir: dir, name: "panel-archive")
        render(
            MenuView(model: model, onOpen: {}, onSettings: {}, onQuit: {}),
            dir: dir,
            name: "panel-menu"
        )
        render(SettingsPanelView(onDone: {}), dir: dir, name: "panel-settings", width: 380, height: 960)
        render(PanelView(model: freshModel()), dir: dir, name: "panel-firstrun")

        // Language matrix: Chinese + Japanese + Spanish panel renders.
        let savedLanguage = Preferences.shared.language
        for (code, tag) in [(LanguagePreference.chinese, "zh"), (.japanese, "ja"), (.spanish, "es")] {
            Preferences.shared.language = code
            render(PanelView(model: freshModel()), dir: dir, name: "panel-" + tag)
        }
        Preferences.shared.language = .chinese
        render(SettingsPanelView(onDone: {}), dir: dir, name: "panel-settings-zh", width: 380, height: 960)
        Preferences.shared.language = savedLanguage
        exit(0)
    }

    private static func freshModel() -> PanelModel {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("vane-firstrun-\(UUID().uuidString)", isDirectory: true)
        let store = VaneStore(path: dir.appendingPathComponent("store.json"))
        return PanelModel(store: store)
    }

    private static func render<V: View>(_ view: V, dir: String, name: String, width: CGFloat = 352, height: CGFloat = 560) {
        let variants: [(String, NSAppearance.Name)] = [("dark", .darkAqua), ("light", .aqua)]
        for (variant, appearanceName) in variants {
            let content = ZStack {
                Color(nsColor: .windowBackgroundColor)
                view
            }
            let hosting = NSHostingView(rootView: content)
            hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
            hosting.appearance = NSAppearance(named: appearanceName)
            hosting.layoutSubtreeIfNeeded()

            guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { continue }
            hosting.cacheDisplay(in: hosting.bounds, to: rep)

            if let data = rep.representation(using: .png, properties: [:]) {
                let path = "\(dir)/\(name)-\(variant).png"
                try? data.write(to: URL(fileURLWithPath: path))
                print("SNAPSHOT \(path) \(rep.pixelsWide)x\(rep.pixelsHigh)")
            }
        }
    }

    private static func seededModel() -> PanelModel {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("vane-snapshot-\(UUID().uuidString)", isDirectory: true)
        let store = VaneStore(path: dir.appendingPathComponent("store.json"))

        let calendar = Calendar.current
        let now = Date()
        let twoDaysAgo = VaneStore.key(for: calendar.date(byAdding: .day, value: -2, to: now)!)
        let yesterday = VaneStore.key(for: calendar.date(byAdding: .day, value: -1, to: now)!)

        store.put(DayRecord(key: twoDaysAgo, outcomes: [Outcome(title: "Reply to Anna re brief")]))
        store.put(DayRecord(key: yesterday, outcomes: [Outcome(title: "Renew passport form")]))

        // History for the heat strip + month grid: varied focus days over ~5 months.
        let historyOffsets = [-150, -143, -136, -129, -122, -115, -108, -101, -94, -87, -80, -73, -66, -59, -52, -45, -38, -34, -27, -23, -19, -15, -12, -9, -6, -3]
        let historySeconds = [5400, 0, 3600, 7200, 1800, 4500, 900, 6300, 2700, 5400, 0, 3600, 7200, 1800, 2400, 4200, 2100, 5400, 1800, 7200, 900, 3600, 6300, 2400, 5400, 2700]
        for (offset, seconds) in zip(historyOffsets, historySeconds) where seconds > 0 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
            let key = VaneStore.key(for: date, calendar: calendar)
            var block = Outcome(title: "Work block", state: .done)
            block.focusSeconds = seconds
            store.put(DayRecord(key: key, outcomes: [block]))
        }
        var annaFocus = Outcome(title: "Reply to Anna re brief")
        annaFocus.focusSeconds = 1500
        store.put(DayRecord(key: twoDaysAgo, outcomes: [annaFocus]))
        var passportFocus = Outcome(title: "Renew passport form")
        passportFocus.focusSeconds = 2700
        store.put(DayRecord(key: yesterday, outcomes: [passportFocus]))

        store.updateToday { record in
            record.mission = "Ship the wake brief"
            var pinned = Outcome(title: "Draft the spike notes")
            pinned.urgent = true
            pinned.carriedFrom = twoDaysAgo
            pinned.startTimer(at: Date().addingTimeInterval(-137)) // running: shows ticking 02:17
            var done = Outcome(title: "Wire wake detection", state: .done)
            done.focusSeconds = 642 // logged: 10:42
            record.outcomes = [
                pinned,
                done,
                Outcome(title: "Test the resume card"),
            ]
        }

        return PanelModel(store: store)
    }
}
