# Hacking on it

[← README](../README.md)


```bash
git clone https://github.com/fabandrade88/OmaWidgets.git
cd OmaWidgets
./tests/run.sh              # manifest, model, QML, and the probe on this machine
./scripts/omawidgets-dev-sync
omarchy plugin enable io.github.fabandrade88.omawidgets --section right
```

Saving a file under `~/.config/omarchy/plugins/` hot-reloads it. Run
`./scripts/omawidgets-dev-sync` again to push your changes there, or
`omarchy-shell shell rescanPlugins` to force a reload.

```bash
qs log -p "${OMARCHY_PATH:-/usr/share/omarchy}/shell" --tail 40
```

## How it is put together

Everything that parses or decides lives in `model/` as plain JavaScript with no
QML imports, so `node` runs the same source the shell does. A model file may use
another with QML's own `.import "Other.js" as Other`; `tests/harness.js` reads
that line under node as a `require` of the same file, so the tests still load
the source unchanged. Everything in QML is
either a service that reads files or a component that draws, and each folder is
one of those jobs.

```
manifest.json     three kinds: a service, a bar widget, an overlay
Service.qml       the one long-lived instance: owns every sampler and the desktop surface
BarWidget.qml     the bar icon, the settings popup, and the only write path to shell.json
Overlay.qml       the summoned surface

services/         everything that reads the machine
  SystemService     CPU and memory, on a gated timer
  GpuService        GPU, from sysfs or nvidia-smi
  PodsService       AirPods, from a file watch — no timer
  PowerService      UPower, and the power profile
  MediaService      MPRIS: player selection and transport
  TodoService       the to-do file, the Pomodoro countdown, and the alarm
  WidgetServices    the samplers of the cards added since: the `hub` cards read
  CalendarService   runs scripts/omawidgets-calendar and keeps the agenda
  NotesService      the notes shown and typed; NotesFolder lists, NoteSaver writes
  StorageService    df once a minute, /proc/net/dev on the sampling interval
  ClockService      the time, on the minute or second; zone offsets on the hour
  WeatherService    Open-Meteo through Fetcher, every thirty minutes while shown
  PhotosService     lists the folder, copies each picture through Fetcher local-image
  ShortcutsService  runs a shortcut id as the Omarchy script its table names
  HardwareProbe     runs scripts/omawidgets-probe once per session
  GuardedFile       a watched file with a size it refuses to keep re-reading
  ServiceIpc        the `omawidgets` IPC target

surfaces/         where the cards are put, and how they are arranged
  DesktopSurface    layer-shell windows on WlrLayer.Bottom, one per screen
  OverlaySurface    the dimmed full-screen surface
  CardStack         picks full cards or compact tiles
  PackedLayout      places, selects and drags; CardColumn and TileGrid are its delegates
  BoardWindow       the tile grid's window: the whole screen, input masked to the tiles
  TileBoard         the tile grid: cells, placement, dragging; TileSlot is one tile
  Arranger          the selection, and what hiding or dragging asks for

cards/            the full cards, and the parts only they use
  Card, SystemCard, MediaCard, PodsCard, BatteryCard, PowerCard, TodoCard
  CardLoader        one card by id, wired once for the columns and the grid
  MoreCards         the cards added since, by id: CalendarCard, NotesCard, StorageCard, ClockCard, WeatherCard, PhotoCard, ShortcutsCard
  CoreBars, HistoryGraph, MetricRow, PomodoroDial, TodoRow, TodoComposer

tiles/            compact mode, and small tiles on the grid
  Tile, SystemTile, MediaTile, PodsTile, TodoTile
  TileLoader        one compact tile by id, shared by compact mode and the grid
  MoreTiles         the compact tiles of the cards added since

settings/         the contents of the bar popup
  SettingsPanel, CardsSection, LayoutSettings, TodoSettings,
  ExpanderSection, ChoiceRow, StepperRow, ToggleRow, PositionGrid

ui/               drawing shared by more than one of the above
  IconRing, RingGauge, MetricGauge, MeterBar, CloseButton,
  ProfileSelector, MediaControls, PodGauge, PodMark, TodoColors (singleton)

model/            pure JavaScript, no QML imports — `node` runs it
  Sysfs             /proc and hwmon parsers
  Gpu               one shape from three driver families
  Pods              the librepods status file, defensively
  Power             battery presentation, and the profile allowlist
  Media             MPRIS player selection and track presentation
  Todo, TodoList    the to-do file format, list operations, deadline urgency
  Pomodoro          the focus and break cycle
  DateTime          reading and writing deadlines in the chosen format
  Layout, Pack      which widgets are worth drawing, and column packing
  Grid, Cells       the tile grid in cells (placing, pushing) and in pixels
  Sizes             the small, medium and large size each card offers on the grid
  Arrange           selecting, hiding and reordering
  Settings, Coerce  normalisation and clamping, and the readers it is built from
  WidgetSettings    the options of the cards added since
  Ical, Calendar    reading .ics text; expanding repeats into an agenda
  Notes             what a note may hold, and the lines shown of it
  Storage           df's table and /proc/net/dev, and the rates between readings
  WorldClock        zone names, the helper's offsets, and times in other places
  Weather           the one URL it fetches, Open-Meteo's answer checked, WMO codes
  Photos            the folder's list read again, and a shuffle with no repeats
  Shortcuts         the fixed table of what a button may run, and the ids chosen
  Format, Series    numbers and units; bounded sample history
  Probe             the probe's output, and the path allowlist

scripts/omawidgets-probe      one-shot sensor discovery, no arguments, read-only
scripts/omawidgets-probe-gpu  the GPU half of it, sourced rather than run
scripts/omawidgets-calendar   lists and reads .ics files under hard ceilings
scripts/omawidgets-zones      each IANA zone's UTC offset from tzdata, names checked twice
scripts/omawidgets-photos     lists one folder's pictures, bounded, one clean path a line
scripts/omawidgets-notes      lists the notes folder (name, time, first line) and saves a note, bounded
scripts/omawidgets-dev-sync
```

A component in another folder is reached with a directory import —
`import "../ui"` — so every file says at the top which layers it depends on.

Every source file is 200 lines or fewer, and `./tests/run.sh` fails if one
stops being: a file that outgrows the limit is doing more than one job.

## Tests

```bash
./tests/run.sh
```

- **`model.test.js`** — formatting, `/proc` parsing, GPU normalisation across all
  three driver families, bounded history.
- **`input.test.js`** — the paths where being wrong has consequences: the power
  profile allowlist, truncated and hostile librepods JSON, hand-edited settings.
- **`layout.test.js`** — card and tile arrangement, window anchoring, and column
  packing including two-column items.
- **`arrange.test.js`** — selecting, hiding and reordering, and which player the
  media card should follow, including the QML-list case that is indexable but is
  not a JavaScript `Array`.
- **`grid.test.js`** — the tile grid: placing saved and fresh tiles, pushing on a
  drop, the keyboard nudge, the pixels, hostile `tiles` values, and 400 random
  boards and drops that must never overlap or lose a tile.
- **`sizes.test.js`** — tile sizes: what each card offers, hostile `sizes`
  values, resizing that pushes or moves, and 300 random resizes that must never
  overlap.
- **`calendar.test.js`** — reading `.ics` text, hostile and truncated input,
  every repeat rule the card expands, edited and skipped occurrences, a daylight
  saving change, and a rule from 1900 that must still be quick. `calendar.sh`
  runs the helper against FIFOs, symlinks, oversized files and bad arguments.
- **`storage.test.js`** — `df` output with subvolumes, spaces, virtual and
  hostile rows; `/proc/net/dev` with tunnels, bridges and counters that reset.
- **`clock.test.js`** — zone names that are paths, options or substitutions;
  the zones helper run for real and checked against `date`; times, day hints
  and ISO weeks.
- **`weather.test.js`** — locations that smuggle query strings or newlines,
  the URL against the fetch helper's pattern, and answers with wrong types,
  impossible readings, too many days and a `__proto__` key.
- **`photos.test.js`** — lists with paths outside the folder, `..` and control
  characters; the listing helper run against hidden files, symlinks, a FIFO,
  names with newlines and folders too deep.
- **`shortcuts.test.js`** — ids that are commands, paths, shell or prototype
  names; `OMARCHY_PATH` values that are relative or carry `..`; and every
  command in the table checked against the installed Omarchy.
- **`widgets.test.js`** — the cards added since: off on a fresh install, known
  to every table, their settings from hostile values, and the manifest's
  defaults against the code's.
- **`todo.test.js`** — the to-do file in both directions, deadline urgency, and
  the Pomodoro cycle.
- **`datetime.test.js`** — parsing and formatting deadlines in every supported
  format, including dates that do not exist and the placeholders themselves.
- **`security.test.js`** — what may reach a command, an argument vector or a
  path.
- **`hostile.test.js`** — what a media player registered by any application, a
  separate daemon, or a hand-edited file may put in front of you.
- **`glyphs.test.js`** — every Nerd Font glyph in the source, against the font
  the bar actually uses. It catches both a codepoint the font lacks and a
  malformed surrogate pair, which is not one character at all and looks like a
  styling problem rather than the typo it is.

`run.sh` also validates the manifest against the shell's own validator, lints
the QML, runs `shellcheck` over the scripts when it is installed, runs the
hardware probe on the machine you are sitting at, and enforces the line limit.

The same suite runs on GitHub Actions for every push to `main` and every pull
request (`.github/workflows/tests.yml`). The runner has no Omarchy desktop, so
the QML lint is skipped there and the manifest is checked as JSON; everything
else runs, including `shellcheck` and the glyph check against the Nerd Font
release the bar ships, pinned by hash.
