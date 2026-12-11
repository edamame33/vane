<p align="center">
  <img src="docs/presentation/01-mornings-without-a-plan.png" alt="Vane — mornings without a plan" width="100%">
</p>

<h1 align="center">Vane</h1>

<p align="center">
  A quiet focus instrument that lives in your menu bar.<br>
  One mission per day. One timer per task. Nothing unfinished slips.
</p>

---

Most productivity tools ask you to maintain them. Vane asks one sentence of you and
keeps score quietly in the background.

**On the first wake of the day** it opens by itself and asks one question:
*what is this day for?* One sentence — not a full plan, not a backlog, not a
kanban board. You type it, hit Esc, and get on with your morning.

**Every outcome under that mission** carries its own focus timer. Start it when
you start, stop it when you stop — tick the task and the timer rests with it.
Tick it back open and the timer continues where it left off. No resets, no
"pomodoro ceremony", no streaks to protect.

**Anything you didn't finish** doesn't vanish overnight. The next morning it's
waiting in the shelf at the top of the panel, one keystroke from being promoted
back to urgent or let go with a clear conscience.

**And at the end of the week** — or six months later — the archive shows you the
truth: a focus heat strip and a month-by-month calendar of where the time
actually went, each day restorable by sliding it back to undone.

<br>

<table>
<tr>
<td><img src="docs/screenshots/panel-dark.png" alt="The panel"></td>
<td><img src="docs/screenshots/archive-dark.png" alt="The archive"></td>
</tr>
<tr>
<td align="center"><em>The panel — monochrome liquid glass, one accent, zero noise</em></td>
<td align="center"><em>The archive — focus strip, month grid, restorable days</em></td>
</tr>
</table>

## Design law

Vane is deliberately small and deliberately strict:

- **Monochrome first.** Ink on glass. The only color in the entire app is the
  focus strip's accent (Graphite, Ember, Moss, Ocean, Rose) — the one sanctioned
  place color may enter.
- **No counters to manage.** The panel shows the mission, the tasks, the shelf,
  and the time you've actually focused. Completion arithmetic belongs in the
  archive, not in your face.
- **Everything is reversible.** Tick, untick, restore a day from the archive,
  promote a leftover, let one go. Nothing is a point of no return.
- **It shows itself, then gets out of the way.** The panel lives in the menu bar,
  opens on wake, closes on Esc.

## Features

- Wake brief: opens on the first wake of the day, one-sentence mission, Esc to skip
- Per-task focus timers that pause on tick and resume on untick — without resetting
- Leftover shelf: unfinished work returns the next day; promote to urgent or let go
- Archive: 24-week focus heat strip, month calendar with per-day focus time,
  day detail with slide-back-to-undo
- Menu bar glyph: right-click for stats, refresh, settings, quit
- Light and dark mode with contrast-aware accent variants
- 5 UI languages with language-aware date layouts:
  English, Bahasa Indonesia, 简体中文, 日本語, Español
- Date style and duration format preferences (5 date styles each)
- Launch at login, universal binary (Apple Silicon + Intel)

## Build from source

Requires macOS 14 (Sonoma) or later and a Swift 5.9+ toolchain.

```bash
git clone https://github.com/edamame33/vane.git
cd vane
swift test                 # 24 tests across VaneCore + Stats
swift build                # debug build
./scripts/build-app.sh release   # universal .app bundle in dist/
```

Vane has no Dock icon — after launch, look for the vane glyph in the menu bar.
The first launch of a locally built copy may need right-click → Open to get past
Gatekeeper; the app is ad-hoc signed, not notarized.

## A note on focus math

The panel's countdown is honest arithmetic: it only counts the seconds of
timers you actually started. It knows nothing about streaks, goals or
gamification — the daily target is a reference line in the archive, not a
deadline.

## The Windows client

A Windows build of the same UI lives in a sibling project (`vane-win`): the
panel, archive, settings and all five languages are a shared web UI inside a
tray-bound WebView2 shell, so the layout is identical on both platforms.
Build instructions and installers ship there.

## License

MIT — see [LICENSE](LICENSE).

<p align="center">
  <img src="docs/presentation/03-things-left-unfinished.png" alt="Nothing slips" width="70%">
</p>
