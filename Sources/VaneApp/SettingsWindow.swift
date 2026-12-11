import AppKit
import ServiceManagement
import SwiftUI
import VaneCore

/// Settings as a page inside the menu-bar dropdown panel — attached to the
/// status item like the menu itself, no floating window chrome.
struct SettingsPanelView: View {
    let onDone: () -> Void

    @Bindable private var prefs = Preferences.shared
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var doneHover = false

    @Environment(\.colorScheme) private var panelScheme

    var body: some View {
        ZStack {
            VisualEffectBackground()
            if panelScheme == .light {
                Color(nsColor: .windowBackgroundColor).opacity(0.65)
            }
            content.padding(14)
        }
        .frame(width: 330, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header — same register as the menu: eyebrow + action on the right.
            HStack {
                Text(L("SETTINGS"))
                    .font(.system(size: 10, weight: .medium))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(action: onDone) {
                    Text(L("DONE"))
                        .font(.system(size: 9, weight: .medium))
                        .tracking(0.8)
                        .foregroundStyle(doneHover ? Color.primary : Color.secondary)
                }
                .buttonStyle(.plain)
                .onHover { doneHover = $0 }
                .help(L("DONE"))
            }
            .padding(.bottom, 14)

            section(L("APPEARANCE")) {
                MonochromeSegments(
                    options: [
                        SegmentOption(value: AppearancePreference.system, label: L("System")),
                        SegmentOption(value: .light, label: L("Light")),
                        SegmentOption(value: .dark, label: L("Dark")),
                    ],
                    selection: $prefs.appearance
                )
            }
            .padding(.bottom, 14)

            section(L("FORMAT")) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Date style"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(DateStylePref.allCases, id: \.self) { style in
                            DateStyleRow(
                                example: dateSample(style),
                                suffix: dateSuffix(style),
                                selected: prefs.dateStyle == style,
                                action: { prefs.dateStyle = style }
                            )
                        }
                    }
                    HStack {
                        Text(L("Duration"))
                            .font(.system(size: 12))
                        Spacer()
                        MonochromeSegments(
                            options: [
                                SegmentOption(value: DurationStylePref.clock, label: durationSample(.clock)),
                                SegmentOption(value: .compact, label: durationSample(.compact)),
                            ],
                            selection: $prefs.durationStyle
                        )
                        .frame(width: 140)
                    }
                    .padding(.top, 4)
                }
            }
            .padding(.bottom, 14)

            section(L("FOCUS")) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L("Daily target"))
                            .font(.system(size: 12))
                        Spacer()
                        StepButton(symbol: "minus") {
                            prefs.focusTargetHours = max(1, prefs.focusTargetHours - 1)
                        }
                        Text("\(prefs.focusTargetHours)\(L("h"))")
                            .font(.system(size: 12, design: .monospaced))
                            .frame(width: 36)
                            .multilineTextAlignment(.center)
                        StepButton(symbol: "plus") {
                            prefs.focusTargetHours = min(12, prefs.focusTargetHours + 1)
                        }
                    }
                    HStack {
                        Text(L("Strip color"))
                            .font(.system(size: 12))
                        Spacer()
                        HStack(spacing: 7) {
                            ForEach(StripColor.allCases, id: \.self) { tone in
                                SwatchButton(tone: tone, selected: prefs.stripColor == tone) {
                                    prefs.stripColor = tone
                                }
                            }
                        }
                    }
                }
            }
            .padding(.bottom, 14)

            section(L("LANGUAGE")) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(LanguagePreference.allCases, id: \.self) { language in
                        OptionRow(
                            label: Preferences.languageName(language),
                            selected: prefs.language == language
                        ) {
                            prefs.language = language
                        }
                    }
                }
            }
            .padding(.bottom, 14)

            section(L("STARTUP")) {
                HStack {
                    Text(L("Launch at login"))
                        .font(.system(size: 12))
                    Spacer()
                    MonochromeSwitch(isOn: launchAtLogin, action: toggleLaunchAtLogin)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .tracking(1.0)
                .foregroundStyle(.tertiary)
            content()
        }
    }

    private func dateSample(_ style: DateStylePref) -> String {
        VaneFormatting.date(
            key: sampleDayKey,
            style: style,
            locale: prefs.dateLocale,
            patterns: prefs.datePatterns
        )
    }

    private func dateSuffix(_ style: DateStylePref) -> String {
        switch style {
        case .weekday: return "EEE, D MMM"
        case .short: return "D MMM"
        case .shortYear: return "D MMM YY"
        case .numeric: return "DD/MM/YYYY"
        case .iso: return "YYYY-MM-DD"
        }
    }

    private func durationSample(_ style: DurationStylePref) -> String {
        VaneFormatting.duration(779, style: style, units: prefs.durationUnits)
    }

    private var sampleDayKey: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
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

// MARK: - Controls

/// Monochrome replacement for the stock switch: readable on the glass panel in
/// both appearances, and it never introduces the system accent colour.
private struct MonochromeSwitch: View {
    let isOn: Bool
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(isOn ? Color.primary.opacity(0.92) : Color.primary.opacity(0.15))
                Capsule()
                    .strokeBorder(Color.primary.opacity(hovering ? 0.55 : 0.3), lineWidth: 1)
                Circle()
                    .fill(isOn ? Color(nsColor: .windowBackgroundColor) : Color.primary.opacity(0.65))
                    .padding(2.5)
                    .offset(x: isOn ? 15 : 0)
            }
            .frame(width: 36, height: 21)
            .contentShape(Capsule())
            .animation(.easeOut(duration: 0.18), value: isOn)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(isOn ? "On" : "Off")
    }
}

/// One date-format suggestion: live example left, pattern tokens right.
private struct DateStyleRow: View {
    let example: String
    let suffix: String
    let selected: Bool
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "checkmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(selected ? Color.primary : Color.clear)
                    .frame(width: 14)
                Text(example)
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                Spacer(minLength: 6)
                Text(suffix)
                    .font(.system(size: 10, design: .monospaced))
                    .tracking(0.3)
                    .foregroundStyle(.tertiary)
            }
            .frame(height: 22)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.primary.opacity(hovering ? 0.06 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(suffix)
    }
}

/// One choice in a stacked option list (languages): checkmark, label, ink only.
private struct OptionRow: View {
    let label: String
    let selected: Bool
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "checkmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(selected ? Color.primary : Color.clear)
                    .frame(width: 14)
                Text(label)
                    .font(.system(size: 12, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                Spacer(minLength: 0)
            }
            .frame(height: 22)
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

/// One strip-color choice: a filled swatch; the selected one wears a ring.
private struct SwatchButton: View {
    let tone: StripColor
    let selected: Bool
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .strokeBorder(
                        selected
                            ? Color.primary.opacity(0.9)
                            : Color.primary.opacity(hovering ? 0.4 : 0.18),
                        lineWidth: 1.5
                    )
                Circle()
                    .fill(tone.color.opacity(tone == .graphite ? 0.85 : 1.0))
                    .padding(3)
            }
            .frame(width: 18, height: 18)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(tone.rawValue.capitalized)
    }
}

/// Small monochrome stepper button (− / +).
private struct StepButton: View {
    let symbol: String
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .strokeBorder(Color.primary.opacity(hovering ? 0.55 : 0.3), lineWidth: 1)
                Image(systemName: symbol)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 20, height: 20)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

// MARK: - Monochrome segmented control

/// Stock segmented controls drag the system accent (blue) into a one-accent app.
/// This one is drawn from ink only: selected = ink wash + stroke.
private struct SegmentOption<Value: Hashable>: Identifiable {
    let value: Value
    let label: String
    var id: Value { value }
}

private struct MonochromeSegments<Value: Hashable>: View {
    let options: [SegmentOption<Value>]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(.system(size: 11, weight: selection == option.value ? .semibold : .regular))
                        .foregroundStyle(selection == option.value ? Color.primary : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .frame(height: 22)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.primary.opacity(selection == option.value ? 0.15 : 0))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(
                                    selection == option.value ? Color.primary.opacity(0.45) : Color.clear,
                                    lineWidth: 1
                                )
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }
}
