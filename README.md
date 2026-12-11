<p align="center">
  <img src="docs/presentation/01-mornings-without-a-plan.png" alt="Vane — mornings without a plan" width="100%">
</p>

<h1 align="center">Vane</h1>

<p align="center">
  One mission per day. One timer per task. Nothing unfinished slips.
</p>

<p align="center">
  <a href="https://github.com/edamame33/vane/releases/latest"><img src="https://img.shields.io/github/v/release/edamame33/vane?style=flat-square&label=download" alt="Download"></a>
  <img src="https://img.shields.io/badge/platform-macOS-blue?style=flat-square" alt="Platform">
  <img src="https://img.shields.io/badge/requires-macOS%2014%2B-fa4e49?style=flat-square" alt="Requires macOS 14+">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/edamame33/vane?style=flat-square" alt="License"></a>
  <img src="https://img.shields.io/badge/languages-5-8A2BE2?style=flat-square" alt="5 languages">
</p>

> [!NOTE]
> Vane is in active development. The wake brief, per-task timers, the leftover
> shelf and the archive are complete; the Windows client is next. Download the
> latest release [here](https://github.com/edamame33/vane/releases/latest).

## Install

Download `Vane-0.1.2.dmg` from the [latest release](https://github.com/edamame33/vane/releases/latest), open it, and drag **Vane** into your `Applications` folder.

Vane has no Dock icon — after launch, look for the vane glyph in your menu bar.

> First launch: builds are ad-hoc signed but not notarized, so macOS will ask.
> Right-click the app → **Open**, then confirm once. After that it launches normally.

## How it works

1. **The first wake of the day opens the panel by itself** and asks one question: *what is this day for?* One sentence — not a plan, not a backlog, not a kanban board. Type it, press Return, and get on with your morning.
2. **Every outcome under the mission carries its own focus timer.** Start it when you start. Tick the task and the timer pauses with it; tick it back open and the timer continues where it left off — it never resets.
3. **Anything you didn't finish waits in the shelf at the top of the panel** the next morning, one keystroke from being promoted back to urgent or let go with a clear conscience.
4. **Close the panel with Esc.** The glyph stays in the menu bar — right-click it for stats, settings, archive and quit.
5. **The archive tells you the truth**: a 24-week focus strip and a month-by-month calendar of where the time actually went. Any day can be restored by sliding it back to undone.

## Features & roadmap

- [x] Wake brief — opens on the first wake of the day, one mission sentence, Esc to skip
- [x] Per-task focus timers that pause on tick and resume on untick, without resetting
- [x] Leftover shelf — unfinished work returns the next morning; promote or let go
- [x] Archive — 24-week focus heat strip, month calendar, restorable days
- [x] 5 UI languages with language-aware date layouts (EN, ID, 简体中文, 日本語, Español)
- [x] Light and dark mode with contrast-aware accent variants
- [x] Launch at login — universal binary, Apple Silicon + Intel
- [ ] Homebrew cask
- [ ] Notarized builds
- [ ] Windows client
- [ ] Sync
- [ ] More languages, always

## Gallery

#### The panel — monochrome liquid glass, one accent, zero noise
<img src="docs/screenshots/panel-dark.png" alt="The panel, dark" width="70%">

#### Same panel, light mode
<img src="docs/screenshots/panel-light.png" alt="The panel, light" width="70%">

#### The archive — focus strip, month grid, restorable days
<img src="docs/screenshots/archive-dark.png" alt="The archive" width="70%">

#### The menu bar glyph — stats, refresh, settings, quit
<img src="docs/screenshots/menu-dark.png" alt="Menu bar glyph" width="70%">

#### Settings — language, date style, duration format, accent
<img src="docs/screenshots/settings-dark.png" alt="Settings" width="70%">

#### 简体中文 — one of five UI languages, with language-aware dates
<img src="docs/screenshots/panel-zh.png" alt="Simplified Chinese panel" width="70%">

## Languages

English · Bahasa Indonesia · 简体中文 · 日本語 · Español

The interface ships with all five; dates and durations reorder themselves per language (e.g. `12月9日 周三`). To add a language, extend the strings table in [`Sources/VaneApp/Preferences.swift`](Sources/VaneApp/Preferences.swift) — pull requests are welcome.

## FAQ

### There's no Dock icon. Did Vane launch?
Yes — Vane is a menu-bar app by design (LSUIElement, no Dock presence). Look for the vane glyph on the right side of your menu bar.

### macOS says the app "cannot be opened" or is from an unidentified developer.
Builds are ad-hoc signed, not notarized. Right-click the app in Finder → **Open** → **Open** again. That's needed once per copy; after that it launches normally.

### Where is my data stored?
All of it lives on your Mac, in `~/Library/Application Support/Vane/store.json` — plain, readable JSON. No account, no cloud, no network calls.

### Does the timer keep running when Vane is quit?
Yes. Elapsed time is derived from a start timestamp saved on disk, so quitting Vane doesn't pause a running timer — it keeps counting wall-clock time until you stop it. Stop the timer if you want it stopped.

### How do I add a language?
Add a strings table in [`Sources/VaneApp/Preferences.swift`](Sources/VaneApp/Preferences.swift) — one dictionary per language. The date and duration layouts already know how to reorder themselves.

## Requirements

macOS 14 (Sonoma) or later. Universal binary: Apple Silicon and Intel.

## The Windows client

A Windows build of the same interface lives in a sibling project (`vane-win`): identical panel, archive, settings and five languages, running as a shared web UI inside a tray-bound WebView2 shell. Build instructions and installers ship there.

## Motivation

I built Vane in my spare time, after years of finding Apple's Reminders and Calendar ineffective for the way I actually work. In the meantime the task-management market has become messy: every SaaS tool invents its own system for managing tasks and daily activity, most of them are subscription-based, and your data lives on someone else's server.

Vane is the system I chose to build for myself — one that keeps my data local, stays friendly to use, and doesn't demand that I maintain it. If it makes your mornings quieter too, you're welcome onboard: issues, ideas and pull requests are all open.

## Build from source

Requires macOS 14+ and a Swift 5.9+ toolchain.

```bash
git clone https://github.com/edamame33/vane.git
cd vane
swift test                        # 24 tests (Swift Testing) across VaneCore + Stats
swift build                       # debug build
./scripts/build-app.sh release    # universal .app bundle in dist/
```

## License

[MIT](LICENSE)
