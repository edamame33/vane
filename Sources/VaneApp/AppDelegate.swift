import AppKit
import SwiftUI
import VaneCore

final class VanePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var panel: VanePanel!
    private var hosting: NSHostingView<PanelView>!
    private var model: PanelModel!
    private var menuController: MenuPanelController!

    private var lastAutoClose = Date.distantPast
    private var lastWakePrompt = Date.distantPast
    private var escMonitor: Any?
    private var clickMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Appearance preference applies before any window exists.
        NSApp.appearance = Preferences.shared.appearanceForApply

        // Store at ~/Library/Application Support/Vane/store.json
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Vane", isDirectory: true)
        let store = VaneStore(path: support.appendingPathComponent("store.json"))
        let model = PanelModel(store: store)
        model.onChange = { [weak self] in self?.resizePanel() }
        self.model = model

        menuController = MenuPanelController(model: model)
        menuController.onOpen = { [weak self] in self?.showPanel() }

        // Borderless floating glass panel (v9 treatment — no popover chrome)
        hosting = NSHostingView(rootView: PanelView(model: model))
        panel = VanePanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.contentView = hosting

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = VaneGlyph.image()
            button.action = #selector(handleStatusClick(_:))
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        escMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53 {
                var consumed = false
                if self.panel.isVisible { self.hidePanel(); consumed = true }
                if self.menuController.isVisible { self.menuController.hide(); consumed = true }
                if consumed { return nil }
            }
            return event
        }

        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self else { return }
            let location = NSEvent.mouseLocation
            // clicking the status item itself is handled by the click action
            if let buttonWindow = self.statusItem.button?.window, buttonWindow.frame.contains(location) { return }
            if self.panel.isVisible, !self.panel.frame.contains(location) {
                self.hidePanel(auto: true)
            }
            if let menuFrame = self.menuController.panelFrame, !menuFrame.contains(location) {
                self.menuController.hide()
            }
        }

        // Day rollover + wake: re-resolve today so the panel never edits a stale day.
        NotificationCenter.default.addObserver(
            forName: .NSCalendarDayChanged, object: nil, queue: .main
        ) { [weak self] _ in
            self?.model.refresh()
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.handleWake()
        }

        // Display wake (lid opened on a desk) — same brief path.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.handleWake()
        }

        // Sleep: bank running timers so a focus span never counts sleep hours.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.model.pauseRunningTimers()
        }

        // Preference changes: re-apply appearance (format/language re-render via Observation).
        NotificationCenter.default.addObserver(
            forName: .vanePreferencesChanged, object: nil, queue: .main
        ) { _ in
            NSApp.appearance = Preferences.shared.appearanceForApply
        }
    }

    // MARK: - Wake brief

    /// First wake of the day (05:00 onward): open the board with the mission in focus
    /// and yesterday's mission carried forward as a starting point. Later wakes just
    /// refresh — no nagging. The panel is nonactivating, so this never steals focus
    /// from another app's window.
    private func handleWake() {
        model.refresh()
        guard Date().timeIntervalSince(lastWakePrompt) > 30 else { return }
        lastWakePrompt = Date()

        let calendar = model.store.calendar
        guard calendar.component(.hour, from: Date()) >= 5 else { return }
        let todayKey = model.store.todayKey()
        guard UserDefaults.standard.string(forKey: "VaneLastBriefDay") != todayKey else { return }
        UserDefaults.standard.set(todayKey, forKey: "VaneLastBriefDay")

        model.prefillMissionFromYesterday()
        model.briefPending = true
        showPanel()
    }

    // MARK: - Panel control

    @objc private func handleStatusClick(_ sender: Any?) {
        let isRightClick = NSApp.currentEvent?.type == .rightMouseUp
            || NSApp.currentEvent?.modifierFlags.contains(.control) == true
        if isRightClick {
            if menuController.isVisible {
                menuController.hide()
            } else {
                if panel.isVisible { hidePanel() }
                if let button = statusItem.button {
                    menuController.show(under: button)
                }
            }
        } else {
            menuController.hide()
            togglePanel(sender)
        }
    }

    @objc private func togglePanel(_ sender: Any?) {
        if Date().timeIntervalSince(lastAutoClose) < 0.25 { return }
        if panel.isVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

    private func showPanel() {
        resizePanel()
        if let button = statusItem.button, let buttonWindow = button.window {
            let buttonRect = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
            let screen = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
            let size = panel.frame.size
            var x = buttonRect.midX - size.width / 2
            x = min(x, screen.maxX - size.width - 8)
            x = max(x, screen.minX + 8)
            let y = buttonRect.minY - size.height - 6
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }
        panel.orderFrontRegardless()
        panel.makeKey()
        panel.makeFirstResponder(hosting)
        model.focusRequest += 1
    }

    private func hidePanel(auto: Bool = false) {
        if auto { lastAutoClose = Date() }
        model.pruneEmptyOutcomes()
        panel.orderOut(nil)
    }

    private func resizePanel() {
        hosting.layoutSubtreeIfNeeded()
        let size = hosting.fittingSize
        guard size.width > 0, size.height > 0 else { return }
        var frame = panel.frame
        // keep the top edge anchored (panel grows downward)
        frame.origin.y += frame.size.height - size.height
        frame.size = size
        panel.setFrame(frame, display: true)
    }
}
