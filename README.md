# Cadence

A native macOS screen-time observatory: an immersive, glass-and-aurora dashboard for the hours you actually spend on your Mac.

**[⬇ Download Cadence for macOS (latest DMG)](https://github.com/deadbeefcafe/cadence/releases/latest/download/Cadence.dmg)** · [All releases](https://github.com/deadbeefcafe/cadence/releases) · [Source](https://github.com/deadbeefcafe/cadence)

> Requires macOS 14+ (arm64). The build is ad-hoc signed: on first launch, right-click **Cadence** → **Open** (or run `xattr -dr com.apple.quarantine /Applications/Cadence.app`).

![Cadence — Today dashboard](docs/today.png)

*Today: the Day Dial paints every session as a glowing arc, with rhythm bars, timeline, and top apps.*

![Cadence — Ambient Mode](docs/ambient.jpg)

*Ambient Mode (⌘⇧A): a full-screen cinematic clock wrapped in the day ring.*

## What it does

- **Today** — live screen time, a 24-hour "Day Dial" that paints every app session as a glowing arc, hourly rhythm bars, a day timeline, deep-focus runs, app switches, and your top five apps.
- **Week** — stacked category bars, a 7×24 rhythm heatmap, and automatic insights (peak hour, most-used app, busiest day, average session).
- **Apps** — category donut and a ranked app list with real app icons, switchable between today and the last 7 days.
- **Focus** — deep-focus runs (20+ uninterrupted minutes), focus ratio, and focus-by-day bars.
- **Ambient Mode** (`⌘⇧A`) — full-screen cinematic clock with the day ring, today's stats, and the live app. `Esc` returns.
- **Menu bar** — live today's screen time; click for a summary, Open, Ambient Mode, and Quit.

## Data sources

1. **Apple Screen Time** (`~/Library/Application Support/Knowledge/knowledgeC.db`): when Cadence has **Full Disk Access**, it imports 60 days of `/app/usage` and `/app/inFocus` records (Settings › Privacy & Security › Full Disk Access). Use the **Connect** button in the sidebar or menu bar.
2. **Live capture** (always on): samples the frontmost app every 5 seconds with idle and lock-screen detection, storing sessions in `~/Library/Application Support/Cadence/cadence.sqlite`. On days with Screen Time history, Apple's data is preferred and live capture only fills the tail after the last synced record — no double counting.

Cadence never counts itself, never uploads anything, and has no network code.

## Build

```sh
make app        # builds build/Cadence.app (arm64, macOS 14+)
make install    # copies to /Applications/Cadence.app
make icon       # regenerates Resources/icon.icns
make test       # headless importer/store/aggregation tests
make demo       # seeds build/demo/demo.sqlite for visual QA
```

QA-only environment overrides: `CADENCE_DB_PATH` (alternate SQLite file), `CADENCE_TAB` (`today|week|apps|focus`), `CADENCE_AMBIENT=1`.

## Layout

- `Sources/Models.swift` — categories, usage models, formatting
- `Sources/Store.swift` — SQLite store, day aggregation, Screen Time importer
- `Sources/UsageModel.swift` — live tracker, refresh loop, derived metrics
- `Sources/Theme.swift` — aurora background, glass cards, typography, icons
- `Sources/RootView.swift` — sidebar, top bar, live pill
- `Sources/TodayView.swift`, `WeekView.swift`, `AppsView.swift`, `FocusView.swift`, `AmbientView.swift`
- `Sources/CadenceApp.swift` — app entry, menu bar item, ambient overlay window
- `Tests/main.swift` — synthetic `knowledgeC.db` fixture + aggregation tests
