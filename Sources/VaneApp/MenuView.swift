import AppKit
import ServiceManagement
import SwiftUI

/// The right-click (secondary-click) dropdown: Claude-style status menu,
/// custom-rendered because NSMenu can't do bars or pills.
struct MenuView: View {
    let model: PanelModel
    let onOpen: () -> Void
    let onSettings: () -> Void
    let onQuit: () -> Void

    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    @Environment(\.colorScheme) private var menuScheme

    var body: some View {
        ZStack {
            VisualEffectBackground()
            if menuScheme == .light {
                Color(nsColor: .windowBackgroundColor).opacity(0.65)
            }
            content.padding(12)
        }
        .frame(width: 260, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Vane")
                        .font(.system(size: 15, weight: .semibold))
                    Text("\(L("Version")) \(version)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: onOpen) {
                    Text(L("Open"))
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.primary.opacity(0.08)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help(L("Open"))
            }
            .padding(.bottom, 10)

            divider

            Text("\(L("TODAY")) · \(dateLabel(model.today.key))")
                .font(.system(size: 9, weight: .medium))
                .tracking(0.8)
                .foregroundStyle(.tertiary)
                .padding(.top, 10)
                .padding(.bottom, 4)

            StatRow(
                label: L("Done today"),
                value: "\(model.doneCount) \(L("of")) \(model.totalCount)",
                fraction: model.totalCount > 0 ? Double(model.doneCount) / Double(model.totalCount) : 0
            )

            let target = Preferences.shared.focusTargetHours
            StatRow(
                label: L("Focus today"),
                value: "\(timeLabel(model.todayFocusTotal)) · \(L("of")) \(target)\(L("h"))",
                fraction: Double(model.todayFocusTotal) / Double(max(1, target) * 3600)
            )

            StatRow(
                label: L("Left over"),
                value: leftoverValue,
                fraction: nil
            )

            divider
                .padding(.top, 6)

            MenuActionRow(label: L("Launch at login"), action: toggleLaunchAtLogin) {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(launchAtLogin ? Color.primary : Color.primary.opacity(0.2))
            }

            MenuActionRow(label: L("Settings…"), action: onSettings) {
                EmptyView()
            }

            divider
                .padding(.vertical, 6)

            MenuActionRow(label: L("Quit Vane"), action: onQuit) {
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor))
            .frame(height: 1)
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    private var leftoverValue: String {
        switch model.leftovers.count {
        case 0: return L("None")
        case 1: return L("1 task")
        default: return LF("%d tasks", model.leftovers.count)
        }
    }

    private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("Vane: launch-at-login toggle failed: \(error)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

// MARK: - Rows

private struct StatRow: View {
    let label: String
    let value: String
    let fraction: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .font(.system(size: 13))
                Spacer()
                Text(value)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            if let fraction {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(0.12))
                        Capsule()
                            .fill(Color.primary.opacity(0.7))
                            .frame(width: max(0, geo.size.width * min(1, fraction)))
                    }
                }
                .frame(height: 4)
            }
        }
        .padding(.vertical, 5)
    }
}

private struct MenuActionRow<Trailing: View>: View {
    let label: String
    let action: () -> Void
    @ViewBuilder let trailing: () -> Trailing

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack {
                Text(label)
                    .font(.system(size: 13))
                Spacer()
                trailing()
            }
            .frame(height: 26)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.primary.opacity(hovering ? 0.06 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

// MARK: - Controller

final class MenuPanelController {
    enum Page { case menu, settings }

    private let model: PanelModel
    private var panel: NSPanel?
    private weak var anchorButton: NSStatusBarButton?

    private(set) var isVisible = false
    var onOpen: (() -> Void)?

    init(model: PanelModel) {
        self.model = model
    }

    var panelFrame: NSRect? { isVisible ? panel?.frame : nil }

    func show(under button: NSStatusBarButton, page: Page = .menu) {
        anchorButton = button
        model.refresh()

        let root: AnyView
        switch page {
        case .menu:
            root = AnyView(MenuView(
                model: model,
                onOpen: { [weak self] in
                    self?.hide()
                    self?.onOpen?()
                },
                onSettings: { [weak self] in
                    self?.showPage(.settings)
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            ))
        case .settings:
            root = AnyView(SettingsPanelView(onDone: { [weak self] in
                self?.showPage(.menu)
            }))
        }

        let hosting = NSHostingView(rootView: root)
        hosting.layoutSubtreeIfNeeded()
        let size = hosting.fittingSize

        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.contentView = hosting
        panel.setContentSize(size)

        let buttonRect = button.window.map { $0.convertToScreen(button.convert(button.bounds, to: nil)) }
            ?? NSRect(x: 0, y: 0, width: 24, height: 24)
        let screen = button.window?.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
        var x = buttonRect.maxX - size.width
        x = min(x, screen.maxX - size.width - 8)
        x = max(x, screen.minX + 8)
        let y = buttonRect.minY - size.height - 6
        panel.setFrameOrigin(NSPoint(x: x, y: y))

        panel.orderFrontRegardless()
        isVisible = true
    }

    private func showPage(_ page: Page) {
        guard let button = anchorButton else { return }
        show(under: button, page: page)
    }

    func hide() {
        panel?.orderOut(nil)
        isVisible = false
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 260, height: 200),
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
        return panel
    }
}
