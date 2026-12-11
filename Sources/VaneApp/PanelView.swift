import SwiftUI
import VaneCore

fileprivate enum PanelFocus: Hashable {
    case mission
    case outcome(UUID)
}

struct PanelView: View {
    let model: PanelModel

    @FocusState private var focus: PanelFocus?
    @State private var modeHover = false

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            VisualEffectBackground()
            if scheme == .light {
                Color(nsColor: .windowBackgroundColor).opacity(0.65)
            }
            content.padding(14)
        }
        .frame(width: 320, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onAppear {
            if model.today.mission.isEmpty { focus = .mission }
        }
        .onChange(of: model.focusRequest) { _, _ in
            // Panel just opened: focus the mission when it's empty, or when this is
            // the wake brief (mission prefilled — he wants to adjust or accept it).
            // Otherwise leave focus alone — never steal keystrokes into an existing row.
            if model.briefPending || model.today.mission.isEmpty {
                focus = .mission
            } else {
                focus = nil
            }
            model.briefPending = false
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(model.mode == .today ? L("TODAY") : L("ARCHIVE"))
                    .font(.system(size: 10, weight: .medium))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)

                Spacer()

                Button(action: { model.toggleMode() }) {
                    Text(model.mode == .today ? L("ARCHIVE") : L("TODAY"))
                        .font(.system(size: 9, weight: .medium))
                        .tracking(0.8)
                        .foregroundStyle(modeHover ? Color.primary : Color.secondary)
                }
                .buttonStyle(.plain)
                .onHover { modeHover = $0 }
                .help(model.mode == .today ? L("Browse past days") : L("Back to today"))
            }

            if model.mode == .today {
                todayContent
            } else {
                archiveContent
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Today

    private var todayContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextField(L("What is today for?"), text: missionBinding)
                .textFieldStyle(.plain)
                .font(.system(size: 17, weight: .semibold))
                .focused($focus, equals: .mission)
                .onSubmit { focus = nil }
                .padding(.top, 8)

            if !model.leftovers.isEmpty {
                shelfView
            }

            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)
                .padding(.vertical, 10)

            VStack(alignment: .leading, spacing: 7) {
                ForEach(model.today.outcomes) { outcome in
                    OutcomeRow(model: model, outcome: outcome, focused: $focus, onSubmit: { submit(outcome) })
                }
                AddRow(action: addOutcome)
            }

            if model.isFirstRun, model.today.outcomes.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("Type the day's mission above — one sentence is enough."))
                    Text(L("Add outcomes below it; each one gets a focus timer."))
                    Text(L("Anything unfinished comes back tomorrow, in the shelf."))
                }
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .padding(.top, 12)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(L("You've been focused for"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Text(timeLabel(model.todayFocusTotal))
                    .font(.system(size: 16, design: .monospaced))
                    .foregroundStyle(Preferences.shared.stripColor.color(for: scheme))
            }
            .padding(.top, 16)
            .padding(.bottom, 2)

            if model.saveFailed {
                Text(L("NOT SAVING — CHECK DISK"))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var shelfView: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(L("LEFT OVER"))
                .font(.system(size: 9, weight: .medium))
                .tracking(0.8)
                .foregroundStyle(.tertiary)
                .padding(.bottom, 2)

            ForEach(model.leftovers) { leftover in
                ShelfRow(
                    leftover: leftover,
                    onPromote: { model.promote(leftover) },
                    onLetGo: { model.letGo(leftover) }
                )
            }
        }
        .padding(.top, 12)
    }

    // MARK: - Archive

    private var archiveContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                heatStripView
                monthView

                if let day = model.selectedArchiveDay {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(day.mission.isEmpty ? L("Untitled day") : day.mission)
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text(dateLabel(day.key))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.bottom, 2)

                        ForEach(day.outcomes.filter { $0.state != .archived && !$0.title.isEmpty }, id: \.id) { outcome in
                            ArchiveRow(outcome: outcome) {
                                model.revert(dayKey: day.key, id: outcome.id)
                            }
                        }

                        daySummary(day)
                    }
                    .padding(.top, 2)
                }
            }
            .padding(.top, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 520)
    }

    private var heatStripView: some View {
        let gap: CGFloat = 2
        let weeks = max(1, model.heat.count)
        let cell = max(6, (Self.panelContentWidth - gap * CGFloat(weeks - 1)) / CGFloat(weeks))
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(L("FOCUS")) · \(L("6 MONTHS"))")
                    .font(.system(size: 9, weight: .medium))
                    .tracking(0.8)
                    .foregroundStyle(.tertiary)
                Spacer()
                if model.heatTotal >= 1800 {
                    Text(LF("%dH", Int((Double(model.heatTotal) / 3600.0).rounded())))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }

            HStack(spacing: gap) {
                ForEach(Array(model.heat.enumerated()), id: \.offset) { _, week in
                    VStack(spacing: gap) {
                        ForEach(Array(week.enumerated()), id: \.offset) { _, entry in
                            RoundedRectangle(cornerRadius: max(1, cell * 0.16), style: .continuous)
                                .fill(heatFill(entry.focusSeconds))
                                .frame(width: cell, height: cell)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var monthView: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 10) {
                monthNavButton("chevron.left", delta: -1)
                Text(monthLabel)
                    .font(.system(size: 10, weight: .medium))
                    .tracking(1.0)
                    .foregroundStyle(.secondary)
                monthNavButton("chevron.right", delta: 1, enabled: model.canStepForward)
                Spacer()
            }
            .padding(.bottom, 2)

            HStack(spacing: 3) {
                ForEach(weekdayHeaders, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 8, weight: .medium))
                        .tracking(0.5)
                        .foregroundStyle(.tertiary)
                        .frame(width: 38, alignment: .leading)
                }
            }

            ForEach(Array(model.monthGrid.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 3) {
                    ForEach(0..<7, id: \.self) { index in
                        if let cell = row[index] {
                            monthCell(cell)
                        } else {
                            Color.clear.frame(width: 38, height: 30)
                        }
                    }
                }
            }
        }
    }

    private func monthNavButton(_ symbol: String, delta: Int, enabled: Bool = true) -> some View {
        Button(action: { model.stepMonth(delta) }) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(enabled ? Color.secondary : Color.secondary.opacity(0.25))
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func monthCell(_ cell: PanelModel.ArchiveCell) -> some View {
        Button(action: { model.selectDay(cell.key) }) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 0) {
                    Text("\(cell.dayNumber)")
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundStyle(.tertiary)
                    Spacer(minLength: 0)
                    if cell.isToday {
                        Circle()
                            .fill(Color.primary.opacity(0.6))
                            .frame(width: 3, height: 3)
                    }
                }
                if cell.focusSeconds > 0 {
                    Text(VaneFormatting.cellDuration(cell.focusSeconds))
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 3)
            .frame(width: 38, height: 30, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(cellTint(cell.focusSeconds))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(cell.isSelected ? Color.primary.opacity(0.9) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(dateLabel(cell.key))
    }

    private func daySummary(_ day: DayRecord) -> some View {
        let visible = day.outcomes.filter { $0.state != .archived }
        let focus = visible.reduce(0) { $0 + $1.focusSeconds }
        return VStack(alignment: .leading, spacing: 3) {
            Text(L("You've been focused for"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text(timeLabel(focus))
                .font(.system(size: 16, design: .monospaced))
                .foregroundStyle(Preferences.shared.stripColor.color(for: scheme))
        }
        .padding(.top, 12)
    }

    private var monthLabel: String {
        let formatter = DateFormatter()
        formatter.locale = Preferences.shared.dateLocale
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: model.displayedMonth).uppercased(with: Preferences.shared.dateLocale)
    }

    private var weekdayHeaders: [String] {
        let formatter = DateFormatter()
        formatter.locale = Preferences.shared.dateLocale
        guard let symbols = formatter.shortStandaloneWeekdaySymbols, symbols.count == 7 else {
            return ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
        }
        let mondayFirst = Array(symbols[1...6]) + [symbols[0]]
        return mondayFirst.map { String($0.prefix(3)).uppercased(with: Preferences.shared.dateLocale) }
    }

    private func heatFill(_ seconds: Int) -> Color {
        let base = Preferences.shared.stripColor.color(for: scheme)
        switch seconds {
        case 0: return base.opacity(0.08)
        case ..<1800: return base.opacity(0.35)
        case ..<3600: return base.opacity(0.60)
        case ..<7200: return base.opacity(0.85)
        default: return base.opacity(1.0)
        }
    }

    private func cellTint(_ seconds: Int) -> Color {
        let base = Preferences.shared.stripColor.color(for: scheme)
        switch seconds {
        case 0: return Color.primary.opacity(0.04)
        case ..<1800: return base.opacity(0.14)
        case ..<3600: return base.opacity(0.22)
        case ..<7200: return base.opacity(0.32)
        default: return base.opacity(0.45)
        }
    }

    private static let panelContentWidth: CGFloat = 292

    // MARK: - Actions

    private var missionBinding: Binding<String> {
        Binding(
            get: { model.today.mission },
            set: { model.setMission($0) }
        )
    }

    private func addOutcome() {
        let id = model.addOutcome()
        DispatchQueue.main.async { focus = .outcome(id) }
    }

    /// Enter on a row: commit and open the next line (todo-list flow).
    /// Enter on an empty row: drop it and release focus.
    private func submit(_ outcome: Outcome) {
        let trimmed = outcome.title.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            model.remove(outcome.id)
            focus = nil
        } else {
            addOutcome()
        }
    }
}

// MARK: - Archive rows

private struct ArchiveRow: View {
    let outcome: Outcome
    let onRevert: () -> Void

    @State private var offset: CGFloat = 0
    @State private var hovering = false
    @State private var titleWidth: CGFloat = 0
    @State private var fieldWidth: CGFloat = 0

    @Environment(\.colorScheme) private var archiveScheme

    private var isDone: Bool { outcome.state == .done }

    private var showMarquee: Bool {
        hovering && titleWidth > fieldWidth + 1
    }

    var body: some View {
        HStack(spacing: 7) {
            Group {
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.secondary)
                } else {
                    Circle()
                        .strokeBorder(Color.secondary, lineWidth: 1)
                        .frame(width: 12, height: 12)
                }
            }
            .frame(width: 14)

            ZStack(alignment: .leading) {
                Text(outcome.title)
                    .font(.system(size: 12))
                    .foregroundStyle(showMarquee ? Color.clear : (isDone ? Color.secondary : Color.primary))
                    .lineLimit(1)

                if showMarquee {
                    MarqueeText(
                        text: outcome.title,
                        font: .system(size: 12),
                        color: isDone ? Color.secondary : Color.primary,
                        distance: titleWidth - fieldWidth + 4
                    )
                    .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipped()
            .background(GeometryReader { proxy in
                Color.clear.preference(key: TitleFieldWidthKey.self, value: proxy.size.width)
            })
            .background(
                Text(outcome.title)
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .fixedSize()
                    .hidden()
                    .background(GeometryReader { proxy in
                        Color.clear.preference(key: TitleTextWidthKey.self, value: proxy.size.width)
                    })
                    .frame(maxWidth: .infinity, alignment: .leading)
            )
            .onPreferenceChange(TitleFieldWidthKey.self) { fieldWidth = $0 }
            .onPreferenceChange(TitleTextWidthKey.self) { titleWidth = $0 }

            if outcome.focusSeconds > 0 {
                Text(timeLabel(outcome.focusSeconds))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 4)

            if outcome.urgent {
                Text(L("URGENT"))
                    .font(.system(size: 8, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Preferences.shared.stripColor.color(for: archiveScheme))
            }
        }
        .frame(height: 20)
        .contentShape(Rectangle())
        .offset(x: offset)
        .overlay(alignment: .trailing) {
            if isDone {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.uturn.left")
                        .font(.system(size: 9, weight: .medium))
                    Text(L("redo"))
                        .font(.system(size: 9, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .opacity(min(1, max(0, -offset / 40)))
            }
        }
        .gesture(slideGesture)
        .onHover { hovering = $0 }
    }

    /// Slide left past the threshold to put a done task back to undone.
    private var slideGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard isDone else { return }
                offset = max(-60, min(0, value.translation.width))
            }
            .onEnded { _ in
                if isDone, offset <= -42 { onRevert() }
                withAnimation(.easeOut(duration: 0.16)) { offset = 0 }
            }
    }
}

// MARK: - Today's rows

private struct ShelfRow: View {
    let leftover: VaneStore.Leftover
    let onPromote: () -> Void
    let onLetGo: () -> Void

    @State private var hovering = false

    var body: some View {
        HStack(spacing: 6) {
            Text(leftover.outcome.title)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(ageLabel(for: leftover.dayKey))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)

            Spacer(minLength: 8)

            Button(action: onPromote) {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 9, weight: .medium))
                    Text(L("Urgent"))
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(hovering ? Color.primary : Color.secondary)
            }
            .buttonStyle(.plain)
            .help(L("Send to top as urgent"))

            Button(action: onLetGo) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(Color.secondary.opacity(hovering ? 0.7 : 0.4))
            }
            .buttonStyle(.plain)
            .help(L("Let go"))
        }
        .frame(height: 22)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}

private struct OutcomeRow: View {
    let model: PanelModel
    let outcome: Outcome
    var focused: FocusState<PanelFocus?>.Binding
    let onSubmit: () -> Void

    @State private var hovering = false
    @State private var titleWidth: CGFloat = 0
    @State private var fieldWidth: CGFloat = 0

    var body: some View {
        HStack(spacing: 0) {
            Button(action: {
                if outcome.urgent {
                    model.setUrgent(outcome.id, false)
                } else {
                    model.toggle(outcome.id)
                }
            }) {
                ZStack {
                    if outcome.urgent {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(urgentAccent.opacity(0.9))
                            .frame(width: 2, height: 14)
                    } else {
                        Circle()
                            .strokeBorder(Color.secondary, lineWidth: 1)
                            .frame(width: 14, height: 14)
                        if outcome.state == .done {
                            Image(systemName: "checkmark")
                                .font(.system(size: 8, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(L(outcome.urgent ? "Remove urgency" : "Check off"))

            ZStack(alignment: .leading) {
                TextField("", text: titleBinding)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: outcome.urgent ? .semibold : .regular))
                    .foregroundStyle(showMarquee ? Color.clear : (outcome.state == .done ? Color.secondary : Color.primary))
                    .focused(focused, equals: .outcome(outcome.id))
                    .onSubmit(onSubmit)

                if showMarquee {
                    MarqueeText(
                        text: outcome.title,
                        font: .system(size: 13, weight: outcome.urgent ? .semibold : .regular),
                        color: outcome.state == .done ? Color.secondary : Color.primary,
                        distance: titleWidth - fieldWidth + 4
                    )
                    .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipped()
            .background(GeometryReader { proxy in
                Color.clear.preference(key: TitleFieldWidthKey.self, value: proxy.size.width)
            })
            .background(
                Text(outcome.title)
                    .font(.system(size: 13, weight: outcome.urgent ? .semibold : .regular))
                    .lineLimit(1)
                    .fixedSize()
                    .hidden()
                    .background(GeometryReader { proxy in
                        Color.clear.preference(key: TitleTextWidthKey.self, value: proxy.size.width)
                    })
                    .frame(maxWidth: .infinity, alignment: .leading)
            )
            .onPreferenceChange(TitleFieldWidthKey.self) { fieldWidth = $0 }
            .onPreferenceChange(TitleTextWidthKey.self) { titleWidth = $0 }

            if outcome.urgent {
                Text(L("URGENT"))
                    .font(.system(size: 7, weight: .semibold))
                    .tracking(0.9)
                    .foregroundStyle(urgentAccent)
                    .padding(.leading, 6)
            }

            let elapsed = model.elapsedSeconds(for: outcome)
            if elapsed > 0 {
                Text(timeLabel(elapsed))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 6)
            }

            Button(action: { model.toggleTimer(outcome.id) }) {
                Image(systemName: outcome.isTimerRunning ? "stop.fill" : "play.fill")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(outcome.isTimerRunning ? Color.primary : Color.secondary.opacity(hovering ? 0.85 : 0.3))
                    .frame(width: 20, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(outcome.state == .done)
            .opacity(outcome.state == .done ? 0.25 : 1)
            .help(L(outcome.isTimerRunning ? "Stop timer" : "Start focus timer"))
        }
        .frame(height: 22)
        .background(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(outcome.urgent ? urgentAccent.opacity(outcome.state == .done ? 0.05 : 0.13) : Color.clear)
                .padding(.horizontal, -6)
        )
        .onHover { hovering = $0 }
    }

    private var titleBinding: Binding<String> {
        Binding(
            get: { outcome.title },
            set: { model.rename(outcome.id, to: $0) }
        )
    }

    /// Hover-to-read: scroll only when the title is actually truncated and not being edited.
    private var showMarquee: Bool {
        hovering
            && focused.wrappedValue != .outcome(outcome.id)
            && titleWidth > fieldWidth + 1
    }

    /// The chosen strip accent also points at urgency. Graphite keeps it ink.
    @Environment(\.colorScheme) private var scheme

    private var urgentAccent: Color {
        Preferences.shared.stripColor.color(for: scheme)
    }
}

private struct AddRow: View {
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 9, weight: .semibold))
                    .frame(width: 14)
                Text(L("New outcome"))
                    .font(.system(size: 13))
            }
            .foregroundStyle(hovering ? Color.primary.opacity(0.8) : Color.secondary)
            .frame(height: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

// MARK: - Helpers

private func ageLabel(for dayKey: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    guard let date = formatter.date(from: dayKey) else { return "" }
    let days = Calendar.current.dateComponents([.day], from: date, to: Date()).day ?? 0
    return days > 0 ? "\(days)d" : ""
}

func timeLabel(_ seconds: Int) -> String {
    VaneFormatting.duration(
        seconds,
        style: Preferences.shared.durationStyle,
        units: Preferences.shared.durationUnits
    )
}

func dateLabel(_ dayKey: String) -> String {
    VaneFormatting.date(
        key: dayKey,
        style: Preferences.shared.dateStyle,
        locale: Preferences.shared.dateLocale,
        patterns: Preferences.shared.datePatterns
    )
}

// MARK: - Material

struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// MARK: - Hover marquee

private struct TitleFieldWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct TitleTextWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Scrolls a long title horizontally while hovered so the full text can be read.
/// Hit-transparent — clicking always lands on the field underneath.
/// One cycle: scroll to the end, glide back, repeat.
private struct MarqueeText: View {
    let text: String
    let font: Font
    let color: Color
    let distance: CGFloat

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize()
            .phaseAnimator([false, true]) { content, scrolled in
                content.offset(x: scrolled ? -distance : 0)
            } animation: { scrolled in
                scrolled
                    ? .linear(duration: max(1.8, Double(distance) / 30.0))
                    : .easeOut(duration: 0.3)
            }
    }
}
