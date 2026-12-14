# Changelog

All notable changes to this plugin are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the version
numbers are the ones in `manifest.json`.

## [1.12.1] — 2026-12-14

### Fixed

- **Notes changed elsewhere are kept on filesystems without an atomic
  exchange too.** Where `renameat2(RENAME_EXCHANGE)` is not available (some
  FUSE mounts, exfat), a save checked the note and then renamed over it, so a
  change landing between the two was lost. The note is now moved aside first,
  checked there, and the new file put in place without replacing anything.
  If the note changed, or anything appeared under its name meanwhile, the
  older version is put back or kept beside it as `<name>-recovered-*.md`
  (unless it is byte for byte what is there), and the words typed go to
  `<name>-conflict.md`, as on every other filesystem. A save stopped in
  between puts the note back; one killed outright leaves it hidden until the
  next listing of the folder, a minute on, made while no save holds the
  folder's lock.
- **Notes save on folders without hard links (exfat).** New notes, conflict
  copies and replacements there now use a rename that refuses to replace,
  where before they failed. A folder with no exchange, no hard links and no
  such rename (some FUSE mounts) no longer replaces a note at all: the save
  fails and the words stay in the card.

## [1.12.0] — 2026-12-12

### Fixed

- **Notes changed elsewhere are no longer overwritten.** When a note was
  edited in another editor or arrived from a sync while the card had unsaved
  words in it, the card's save replaced it. A save now replaces a note only
  while the file still holds what the card read or last wrote (checked by
  MD5 just before the rename); otherwise both are kept, your words in
  `<name>-conflict.md`, which the card opens and labels. That holds while the
  editor is open too, on any number of cards, and when the change makes the
  note too large or not text; the new file is swapped in atomically and
  checked again, so a change landing in the same instant is put back. Raised
  by the marketplace review of 1.11.0.
- **Omarchy 4.6.** The desktop cards and the tile grid failed to load on
  Omarchy 4.6, which removed `ScreenMoveRemap` from the shell. The plugin now
  carries its own copy, so it works on 4.5 and 4.6 alike.
- **Notes are read with a bound.** A note is no longer loaded whole before
  its size is known: it is read through the notes helper, 64 KB at most. A
  note that is not UTF-8 text is shown but not editable, so saving can never
  change its bytes.

- **Theme colours under Qt 6.12.** Qt 6.12, shipped with Omarchy 4.5 and
  later, has a `Color` type of its own that can shadow the theme's. Every card,
  tile and setting now reads the theme as `Commons.Color`, as Omarchy's own
  shell does, and the tests refuse a bare one. The marketplace had flagged it
  as `qt612-unqualified-color`.
- **Notes on a slow disk.** Saving twice in quick succession could show the
  first save's text again for a moment once it landed, and words typed just
  then replaced the second. The note now keeps showing the newest text until
  every save of it has landed.
- **Note names.** A new note never takes the name of one still being saved,
  just deleted, or kept after a failed save. Deleting a new note that never got
  its own file relists the folder at once. Words a failed save keeps last until
  the shell restarts, as the security notes now say.

## [1.11.0] — 2026-12-02

### Added

- **Tile sizes on the grid.** Right-click a tile to step it through the sizes
  its card offers: small, which is the card's compact-mode tile, medium, which
  is the card as before, and on Performance, To-do and Now playing a large one —
  a graph twice as wide, a longer list, the full card with its album. A tile
  that grows pushes what it covers down, or moves to the first spot with room
  when a push would leave the screen. Saved in a new `sizes` setting; the IPC
  verb `resizeSelected` does it from a keybind.
- **Calendar card**, off by default. The next event large, with a countdown and
  its place, and the ones after it by day, read from the `.ics` files in a
  folder (`calendarPath`, or the usual vdirsyncer, khal and Evolution places)
  and never from the network. Repeats are expanded — daily, weekly on chosen
  days, monthly, yearly, with intervals, counts, end dates, skipped and moved
  occurrences — `calendarDays` ahead. On the grid it is 2 × 2, 4 × 4 or 4 × 7.
  The files are read by a new helper, `scripts/omawidgets-calendar`, under hard
  ceilings: four levels deep, regular files only, 512 KB a file, 4,000 files,
  4 MB and ten seconds in all. IPC verb `nextEvent`.
- **Notes card**, off by default: sticky notes on the desktop, listed by first
  line and the time each last changed, one opened with a press; a button for a
  new one, one that opens their folder, and one that moves the note open to
  the Trash. Read-only until the
  pencil is pressed, which asks for the keyboard the way adding a to-do does;
  the check, Escape or a click elsewhere gives it back. Each note is a Markdown
  file in `$XDG_STATE_HOME/omawidgets/notes/`, saved a moment after typing
  stops, cleaned and bounded to 20,000 characters; opening a note writes nothing,
  and a longer one is shown but never written over.
  IPC verbs `note`, `notes`, `newNote` and `appendNote`.
- **Disks & network card**, off by default: how full each real disk is, with
  what is free, and download and upload with a short history. Disks come from
  `df` once a minute, local filesystems only and under a timeout, with btrfs
  subvolumes shown once and virtual filesystems left out; the network from
  `/proc/net/dev`, without loopback, container bridges or VPN tunnels, which
  would count the same bytes twice. IPC verbs `disks` and `network`.
- **Clock card**, off by default: an analog face, the time, date and ISO week,
  and up to four other places from `clockZones` (IANA names), each with how far
  it is and whether it is tomorrow or yesterday there. Offsets come from the
  system's tzdata through `scripts/omawidgets-zones`, which checks each name
  again and passes it only as `TZ=`. `clockSeconds` adds a second hand. IPC
  verb `worldClock`.
- **Weather card**, off by default: the temperature, feel, wind and humidity,
  and up to a week ahead, from Open-Meteo (no key, no account). The place is
  the city of the system's time zone, read from tzdata on this machine, unless
  `weatherLocation` names a city (looked up once with Open-Meteo's geocoding;
  `Porto, PT` keeps to one country) or holds a latitude and longitude. Only
  coordinates rounded to about a kilometre reach the forecast, and the place
  is never guessed from the IP address. Fetched
  through the bounded fetch helper every thirty minutes while shown, and every
  field checked before it is drawn. IPC verb `weather`.
- **Photo frame card**, off by default: a picture from `photosPath` (or
  `~/Pictures`), changing every `photosMinutes` in a shuffled order, the next
  one a click away. The folder is listed by a new bounded helper; each picture
  is copied through the same `local-image` path album art takes, whose byte
  ceiling is now 16 MB for local files only (remote fetches stay at 1 MB).
  IPC verbs `photo` and `nextPhoto`.
- **Shortcuts card**, off by default: up to eight buttons for a terminal, the
  browser, files, a screenshot, the lock, night light and more. What a button
  may run is a fixed table of fifteen Omarchy commands; the `shortcuts` setting
  only picks ids from it and can never name a command, path or argument. IPC
  verbs `shortcuts` and `runShortcut`.
- **Options on the card.** Calendar, Clock, Weather, Photos and Shortcuts show
  a gear when hovered; it, or a right-click, turns the card round to its
  options — the folder, the other time zones, the place, the pictures, which
  buttons — with text fields that turn red on something they cannot hold. The
  same rows are in each card's section of the popup. The desktop never writes
  settings: it asks the bar widget, which accepts only these cards' own keys.

### Changed

- Model files share code with QML's `.import`, which the test harness now reads
  under node. The setting readers moved to `model/Coerce.js`, and `Grid.js`
  takes each card's medium size from `model/Sizes.js` instead of its own copy.
- The compact tiles are built by one shared `TileLoader`, used by compact mode
  and by small tiles on the grid.
- Cards added from now on are drawn by `MoreCards` and `MoreTiles` and read
  their samplers from one `WidgetServices` object, handed down the surfaces as
  `hub`, so a new card is not one more property threaded through each of them.
  A fresh install still shows the first six cards; new ones start off.

### Fixed

- Following a power profile changed elsewhere no longer restarts its watcher
  every five seconds forever when the system bus cannot be reached: it backs
  off to 30 seconds and 5 minutes, then stops.
- Typing into a card on the desktop — adding a to-do, now also a note or a
  card's options — works on the first press. The desktop layer asked for the
  keyboard on demand, which the compositor only grants on the next click, so
  the first keys went nowhere until the field was clicked again; it now holds
  the keyboard for a moment to take it, then goes back to on demand.
- The Power profile card now follows a profile chosen somewhere else, such as
  the battery menu in the Omarchy bar. It used to re-read the profile only at
  startup, on an AC change and after its own write, so a change made elsewhere
  left the card showing the old one. It now listens for the daemon's own change
  announcement.

## [1.10.0] — 2026-11-22

### Added

- **Tile grid** ([#3](https://github.com/fabandrade88/OmaWidgets/issues/3)), off
  by default and switched on with **Tile grid** in the bar popup. The full cards
  become fixed-size tiles on a grid of cells — Performance 4 × 5, To-do 4 × 6,
  Battery and AirPods 4 × 3, Power profile and Now playing 4 × 2 — and a tile's
  height counts the gaps it spans, so battery over power ends exactly where
  Performance does and the edges line up. Idea and design by @szlukabence.
  - Drag a tile to any free cell; empty cells stay empty. Tiles it is dropped
    on are pushed straight down, with a marker showing where it will land, and
    a drop off the board or one that would push a tile off the screen puts
    everything back.
  - Positions are saved in cells, in a new `tiles` setting, so another
    resolution only changes how many cells fit. A hidden card, or Now playing
    while nothing plays, comes back to its cell.
  - The board covers the screen but takes input only on the tiles, so a
    double-click on the empty wallpaper still opens the background picker.
  - New IPC verbs `moveSelectedLeft`, `Right`, `Up` and `Down`, one cell at a
    time.
  - The overlay shows the same board at the same cells, and keeps clear of the
    bar to do it.
  - On the grid, the To-do list scrolls inside its tile, and Power profile and
    Now playing take their compact look. `columns` and `todoRows` apply only
    outside the grid, and compact mode takes precedence over it.

### Changed

- The six cards are built by one shared `CardLoader`, used by the columns and
  the grid alike, so both draw the same cards with the same wiring.
- The test suite runs on GitHub Actions for every push and pull request,
  `shellcheck` included.

### Security

- **Every directory the fetch helper creates is now 0700, not only the last.**
  `mkdir -p -m 700` applies the mode to the deepest directory alone, so a parent
  it had to create took the umask's. Inside a runtime directory that is already
  0700 this exposed nothing, but the intent was every level. Found by
  `shellcheck`, which the new CI runs where it was being skipped locally.

## [1.9.5] — 2026-10-10

### Security

- **A JPEG cover can no longer declare an enormous canvas either.** 1.9.4
  bounded the dimensions a PNG, GIF or BMP declares, but JPEG — the format most
  covers use — reached the decoder unchecked. A JPEG keeps its size in a frame
  header after a variable run of segments, so the helper now walks to it; a
  progressive one is the sharp case, since libjpeg allocates coefficient buffers
  for the whole image before anything scales it down. Images are also bounded by
  area, and a JPEG whose frame header is not within the first 128 KB is refused.
  A 9000×9000 progressive cover of 475 KB was accepted before and is refused now.

## [1.9.4] — 2026-09-24

### Security

- **A `file://` cover that cannot be opened no longer hangs every image in the
  shell.** Remote art was fetched with ceilings; local art still went straight
  to an `Image`, checked only for its scheme and length. Qt runs one
  image-reader thread per QML engine and the shell is one engine, so a path
  whose `open()` blocks — a FIFO with no writer — parked that thread
  permanently, taking bar icons, tray icons, notification images and the lock
  screen with it. One D-Bus property from any application on the session bus
  was enough, with no timeout and no recovery short of restarting the shell.

  Local covers are now copied by the same helper, which refuses anything that
  is not a regular file and reads it under a timeout, so an `Image` only ever
  points at a file this plugin wrote. Measured through the real component: six
  of six queued images still load behind a blocking cover, where one of six did
  before.

- **A file can no longer declare an enormous canvas.** The helper reads the
  dimensions a PNG, GIF or BMP declares and refuses anything over 8192 a side.
  A 389 KB PNG claiming 20000×20000 passed every earlier check; what stopped it
  was Qt's own allocation limit, which is Qt's guarantee and settable, while
  this document credited the plugin's `sourceSize`.

- **Cancelling a fetch now kills the download.** The transfer runs as its own
  process group, so the SIGTERM that cancels the helper takes curl with it.
  Before, the orphan ran on until `--max-time`, so two fetches could overlap.

- **A writer cannot spend the UI thread through a watched file.** `GuardedFile`
  only suppressed re-reads *above* its cap; one byte under it, every write was
  a full re-read, re-convert and re-parse — measured at a few thousand rewrites
  a second to saturate a core. Reads are coalesced now.

- Smaller hardening: the destination directory is resolved before it is written
  to, so a symlinked path component cannot carry a write outside
  `$XDG_RUNTIME_DIR/omawidgets/`; `mv -T` so a destination that is a directory
  is an error rather than a file quietly moved inside it; `.fetch.*`
  temporaries are pruned like everything else; `Media.toArray` and
  `Format.joinMeta` bound the length they will walk, as the other list
  helpers already did; the selection id from IPC is bounded and checked against
  the cards on screen; and the directory is created 0700.

### Fixed

- **The GPU row showed a placeholder on AMD and Intel machines that happen to
  have `nvidia-utils` installed.** Reported as
  [#2](https://github.com/fabandrade88/OmaWidgets/issues/2) by @iboard, with
  the cause and the fix already worked out. The probe named
  `/usr/bin/nvidia-smi` whenever it existed, regardless of which driver the
  card was bound to — and on Arch `nvidia-utils` arrives as a dependency of
  hyprland, aquamarine, libglvnd and steam, so it is routinely installed on
  machines with no NVIDIA hardware. The service then preferred a helper that
  answers "couldn't communicate with the NVIDIA driver" and skipped the amdgpu
  or xe readings that were there all along. The helper is now named only for a
  card actually bound to `nvidia`, and if it ever stops answering the service
  falls back to sysfs instead of showing nothing.

### Changed

- `scripts/omawidgets-dev-install` is now `scripts/omawidgets-dev-sync`. It
  never installed anything for a user — `omarchy plugin add` does that — and a
  filename containing "install" is what makes the marketplace scanner report an
  installer capability for a maintainer to review by hand.

### Fixed

- The test harness no longer binds a fixed port or writes a predictable
  temporary file: either let another local process answer the "hostile" cases
  in the server's place, which is a suite that can be made to pass vacuously.
- The pruning assertion required "at most eight files", which also passed if
  pruning deleted everything or every fetch failed. It now requires exactly
  eight including the newest.
- `tests/fetch.sh` covers 29 cases, up from 17: a body exactly at the cap, a
  redirect loop, a declared image bomb, destination shapes, the local-file
  refusals, and a cancellation.

### Documentation

- `docs/SECURITY.md` said the plugin writes three things and "never
  `shell.json`", while `BarWidget.qml` describes itself as the plugin's write
  path to `shell.json`. It writes five, one of them that entry through the
  host's `updateEntryInline`. It also said "its one helper script takes no
  arguments"; there are three, and one takes four.
- `updateCheck: false` stops the daily check, not an explicit one: the popup
  button and the `checkForUpdate` IPC verb both still ask. Said so.
- Two development screenshots committed by accident in `df84604` — 1.1 MB,
  referenced nowhere — are removed, and `.claude/` is ignored and excluded from
  a dev sync.

## [1.9.3] — 2026-09-23

### Security

- **No network read happens inside the shell process any more.** The
  marketplace review of 1.9.2 found the byte path still ineffective:
  `responseType = "arraybuffer"` makes a body unreadable until it has been
  buffered whole, so the size check could only run after the memory had been
  taken. Checking the text path the same way showed the same flaw one step
  further out — 1.5 MB already buffered by the first readable moment, against a
  64 KB cap. Neither is something a check in QML can fix.

  Both fetches now run in `scripts/omawidgets-fetch`, where curl stops at the
  socket: `--max-filesize` refuses a declared length over the cap, `head -c`
  cuts an undeclared or chunked body at cap + 1 with `SIGPIPE`, `--max-time`
  bounds a slow server, a file that reaches the cap exactly is discarded, and
  `--proto`/`--proto-redir` keep every hop on http(s). The URL and destination
  are arguments rather than a shell string, the destination must be inside
  `$XDG_RUNTIME_DIR/omawidgets/`, and the temporary file comes from `mktemp`.
  `services/BoundedFetch.qml` is gone; nothing in the plugin opens a socket.

- **Fetched files are bounded on the way back in, too** — read through
  `GuardedFile`, which now hands binary callers the bytes it already measured
  rather than a string.

- **A player cannot spend the shell's memory or disk by rewriting its
  metadata.** Artwork changes are coalesced and only one fetch runs at a time;
  fetched files are pruned by age and by count. Measured: 200 URL changes in
  two seconds produce one fetch and leave RSS unchanged.

- **`tests/fetch.sh` runs 17 hostile cases against the helper on every test
  run** — floods, declared oversize, stalls, a redirect off http(s), a
  `file://` URL, a command substitution, a destination outside the runtime
  directory, a cap above the ceiling, a lie about the content type, and the
  pruning.

## [1.9.2] — 2026-09-22

### Security

- **Every network read is bounded before it is held, not after.** Raised in the
  marketplace security review of 1.9.1: the update check started an
  `XMLHttpRequest` with no deadline, and the 64 KB ceiling was applied to
  `responseText` once the whole body had already been buffered. A stalled
  server could hold the request open indefinitely; a large one could be
  buffered whole inside the shell process.

  `services/BoundedFetch.qml` now performs both network reads with three
  limits: a timer that aborts the request whatever state it is in, a
  `Content-Length` check at `HEADERS_RECEIVED` that refuses an oversized
  response before any body arrives, and a check of the partial body at
  `LOADING` that aborts a chunked response the moment it outgrows the cap.
  Measured against a hostile server — a 256 MB chunked flood, a declared 50 MB
  body, and headers followed by silence — each is refused with the shell's RSS
  unchanged.

- **Album art is fetched with the same limits rather than handed to an
  `Image`.** The URL comes from whatever application registered itself on
  MPRIS, and an `Image` given a remote URL downloads whatever arrives, for as
  long as it takes. Covers are now fetched through `BoundedFetch` with a 1 MB
  ceiling, and what comes back must be an image by its own magic bytes — not by
  the `Content-Type` the server claimed. SVG is refused as a document with
  scripting. Decoding stays bounded at 256 pixels a side, and local `file://`
  art is still read directly.

### Fixed

- Aborting a request from inside its own state-change callback wedged the QML
  engine when the server was mid-body. The abort is queued instead, and the
  handler returns first. Found by measuring, not by reading.

## [1.9.1] — 2026-09-22

### Fixed

- **A saved card list came back as the defaults after a shell restart, and the
  next write persisted them.** Reported as
  [#1](https://github.com/fabandrade88/OmaWidgets/issues/1).

  The bar host injects a widget's settings across the QML boundary, and an
  array arrives on the other side as a sequence: it indexes, it has a length,
  and `Array.isArray` says false. `Settings.normalize` gated on `Array.isArray`,
  so it read a perfectly good `cards` list as "no list given" and substituted
  the default six. The desktop then drew all six, and because every write starts
  from those same settings, the next change to *any* setting wrote the defaults
  over the user's list on disk. Lists are now recognised by shape rather than by
  constructor, in `Settings`, `Layout` and `Arrange` alike.

- **A write can no longer regress a field it did not touch.** It merged the
  change into an already-normalised copy, which made every write a rewrite of
  every field: anything the normaliser misread was persisted as a default. It
  now merges onto a faithful copy of what the host injected and normalises once,
  so a setting the change never mentioned survives the round trip.

### Changed

- Card names moved from `Settings` to `Layout`, next to the tile labels that
  name the same cards.

## [1.9.0] — 2026-09-21

### Added

- **It says when a newer version has been published.** The popup grows a
  **Version** section: what you have, what is out, a **Check now** button, and
  an **Update** button that opens a terminal running Omarchy's own
  `omarchy plugin update` — which shows you a diff of what would change before
  touching anything. The plugin never rewrites its own code: skipping that
  review is exactly what makes a self-updater worse than a notice.
- The check is one `GET` of this repository's published `manifest.json`, at most
  once a day, sending nothing. `updateCheck: false` turns the daily check off
  and leaves the button; the answer is remembered between sessions so a restart
  is not a reason to ask again.
- `omarchy-shell omawidgets version` and `checkForUpdate`.

### Changed

- `BarIpc.qml` holds the bar widget's IPC verbs, the way `ServiceIpc.qml` holds
  the service's, and switching a card on or off is `Arrange.toggleCard` — both
  because the widget had grown past the line limit again.

## [1.8.0] — 2026-09-21

### Added

- **The three phases are buttons.** Focus, short break and long break sit under
  the ring as one segmented control, each showing its length. The phase running
  is the one highlighted, and pressing it starts or pauses — so the three
  buttons are the transport as well. The long break used to be reachable only
  by completing four focus rounds in a row.
- **Chaining the rounds is a setting, and it is off.** A phase that ends still
  sounds its alarm, but the next one now waits to be started unless **Chain the
  rounds** is switched on. A break you did not take cannot count down without
  you.
- **A long to-do expands when you click it.** One line, elided, until you want
  the rest; clicking again folds it back. Up to six lines, because a card is
  not a text editor.
- `omarchy-shell omawidgets startPhase focus|short|long` starts one by name.

### Changed

- The phase name no longer sits inside the ring, where "Short break" was wider
  than the ring it was centred in. The segments say which phase it is, and the
  card's own subtitle says so too.
- `PomodoroClock.qml` is its own component. The to-do service was doing two
  jobs — a countdown and a durable list — and had grown past the line limit
  that says so.

## [1.7.5] — 2026-09-21

### Fixed

- **Nothing in the summoned overlay could be clicked.** A MouseArea meant to
  swallow clicks landing in the gaps between cards was the stack's last child,
  which put it over every card: it took each press before a button, a checkbox
  or a text field could. Dismissing now tests the click against the stack's own
  rectangle instead, so nothing sits over the cards at all.
- **And nothing in it could be typed into.** The overlay wraps the cards in the
  shell's `PanelKeyCatcher`, which dispatches letters, Space and Return as
  commands before any focused item sees them — so `j` moved a cursor instead of
  typing a `j`. The catcher now stands down while a field on a card holds
  focus, which is what `blocked` is for.

## [1.7.4] — 2026-09-21

### Changed

- **The to-do card's buttons are one row, not two.** Adding, the archive and
  the sweep-up sat stacked, which cost the card height the list wanted. The
  card is shorter by a row on every surface.

## [1.7.3] — 2026-09-21

### Added

- **The archive is reachable from the desktop card.** Browsing it, putting a
  to-do back and deleting one for good need no keyboard, so the buttons that do
  those things are no longer restricted to the overlay and the bar popup.
- **A to-do can be deleted for good**, from the archive. It is the one action
  here that cannot be undone, so it is offered only there — never a mis-tap
  away from the list you are working through.

### Fixed

- **The composer closes when you click away.** It held on until Escape: now
  losing the keyboard closes it, tapping another widget closes it, and the **+**
  stays put as an **×** while it is open, so there is a way out that does not
  depend on the desktop having been handed a keyboard at all.
- Opening the archive puts the composer away with it, instead of leaving it
  half-open behind a list it cannot add to.
- `ui/qmldir` lists every shared component. A directory that has a qmldir
  resolves only what that file names, so after the move into folders the shared
  drawing was reachable from the shell but not from a plain QML import of `ui/`.

## [1.7.2] — 2026-09-21

### Changed

- **The source is organised into folders.** Fifty-odd QML files sat together in
  the repository root; they are now grouped by the job they do — `services/`
  reads the machine, `surfaces/` places the cards, `cards/`, `tiles/` and
  `settings/` draw them, and `ui/` holds the drawing shared by more than one of
  those. The three entry points named in the manifest stay in the root, where
  the manifest points at them. Components are reached with directory imports, so
  every file states which layers it depends on.
- `PodPill.qml` is gone. Nothing used it.
- **The README is a README again** — what it is, how to install it, what it
  needs, what it does, and screenshots, in about a hundred lines. The long-form
  material moved, unchanged, into `docs/CARDS.md`, `docs/SETTINGS.md`,
  `docs/SECURITY.md` and `docs/DEVELOPMENT.md`.

### Fixed

- The hardware probe's path is resolved relative to the plugin root rather than
  to the file asking for it, so moving `HardwareProbe.qml` into `services/` does
  not cost the Performance card its CPU model, temperature and GPU readings.

## [1.7.1] — 2026-09-21

### Fixed

- **The overlay drew its row wider than the screen.** It set one column per
  card, so six full cards came to 1658px on a 1600px display and the outermost
  two were clipped at the edges. It now takes as many columns as the screen
  actually holds and wraps the rest onto a second row.
- **A freshly started shell ignored the saved layout.** The bar host injects a
  widget's settings after the widget is constructed, so the first push from
  `Component.onCompleted` can carry nothing — and that empty object was stored
  as though it were an answer, pinning the defaults until something wrote a
  setting. An empty push is now ignored, and the host's own config snapshot
  keeps answering until real settings arrive.

### Documentation

- README rewritten around screenshots taken on a running Omarchy desktop: the
  cards in place, the summoned overlay, compact tiles, the to-do card, and the
  settings popup folded and open. Adds a feature summary, the full
  `omarchy plugin` lifecycle, and a note that `disable` drops a widget's
  settings with its bar entry.

## [1.7.0] — 2026-09-21

### Security

- **Bidirectional override characters are stripped** from to-dos, track titles
  and device names. They reorder the text around them, so a to-do reading
  `GNIHTEMOS` rendered as `SOMETHING` — the Trojan Source trick. Found by
  rendering the payload rather than by reading the code.
- **An oversized file is refused before it becomes a string.** Quickshell's
  `FileView` gives no way to bound a read, so the new `GuardedFile` checks the
  byte length of what arrived and, if it is too large, stops re-reading the file
  on every change — rechecking on a slow timer instead, and recovering by itself
  when the file shrinks. A twenty-megabyte state file no longer compounds; it is
  read once and then left alone.
- 330 assertions of adversarial input across every parser: command substitutions,
  shell separators, option-looking strings, path traversal, prototype-pollution
  keys, unrepresentable dates and oversized values. The same payloads were then
  written to the real files on a running shell.

### Fixed

- **NVIDIA GPUs reported nothing at all.** The probe finds `nvidia-smi` and the
  GPU service asked for it through the path allowlist, which only permits `/sys`
  and `/proc` — so the path came back empty and the NVIDIA branch never ran. A
  path that is *executed* now has its own allowlist, separate from paths that are
  merely read.
- A deadline beyond what a date can represent is refused rather than stored: it
  survived as a finite number and then produced an Invalid Date, whose every
  accessor is NaN.

### Performance

- **The progress rings no longer animate their sweep.** Easing an arc
  re-tessellates it every frame; with six rings on screen that measured at 2.6
  points of a core, more than a third of the plugin's entire cost, to soften a
  change that happens every two seconds. Six cards at a 2s interval went from 7.5
  to 4.5 points. Qt's geometry renderer would have saved another 0.6 and was
  rejected as visibly jagged at these sizes.
- Repeaters over the history graph and the per-core bars are bound to a count
  rather than to the array, which is rebuilt on every sample by design — binding
  to it tore down and rebuilt all forty bars each time.
- Confirmed by measurement: with the cards hidden the plugin costs nothing
  measurable over the shell alone.

## [1.6.0] — 2026-09-21

### Added

- **Date and clock formats are settings.** Dates default to **DD-MM-YYYY** and
  the clock to **24-hour**; `dd/MM/yyyy`, `yyyy-MM-dd` and `MM/dd/yyyy` are the
  alternatives, and both are pickable in the popup. The setting drives the
  placeholders, the parsing and every deadline shown on a card.

  Parsing is done by the plugin rather than handed to Qt's locale parser, so what
  a deadline field accepts follows the setting rather than whatever locale the
  session happens to have — and it can be tested without one. Separators are
  interchangeable, so `30/09/2026` is accepted whichever one the format asked
  for, and `6pm`, `18:00`, `1830` and `18.30` all read as six in the evening. A
  date that does not exist, like the 31st of September, is refused rather than
  rolled forward into October the way `Date()` would.

### Fixed

- **The composer stayed open after adding a to-do from the desktop card.** It
  now closes, the **+** comes back, and the keyboard returns to the window you
  were using. Where the composer is permanent — the overlay and the bar popup —
  it stays put and keeps the cursor, so a list can be typed in one go.

## [1.5.1] — 2026-09-21

### Fixed

- **Switching cards on and off did nothing.** Splitting the popup into sections
  cut at the wrong boundary, so the card list ended up inside the Layout section
  and emitted a signal nothing was connected to. It rendered, and it did not
  work. It is now a folding section of switches, wired to the same ordering rule
  as before.
- **There was no way to add a to-do from the card you were looking at.** The
  composer only appeared where a keyboard was already available — the overlay
  and the bar popup — which is not where anyone looks for it. The desktop card
  now has a **+** button that opens the composer and asks the compositor for the
  keyboard, and gives it back when the composer closes. The layer still refuses
  the keyboard the rest of the time, which is what keeps a desktop widget from
  stealing keys from the window you are working in.
- **The compact to-do tile had a pause glyph floating in a corner.** The clock
  and its running state now sit inside the ring, the way the card's dial reads.
  A tile whose mark is a picture rather than a number was also drawing nothing
  at all: the content was hidden unless there was a glyph or a value, and this
  one has neither.

### Changed

- **The popup's long sections fold.** Cards, Layout, and To-do and Pomodoro each
  collapse to a title and a summary of what they are set to, with a chevron that
  turns. Six widgets of switches plus five Pomodoro steppers was most of the
  popup's height.

## [1.5.0] — 2026-09-21

### Added

- **A to-do card with a Pomodoro clock.** The two share a card because they are
  one activity: you run a focus round *at* something. Focus is 25 minutes, the
  short break 5 and the long break 15, with a long break every fourth round, and
  all four are settings. A finished phase starts the next one and sounds an
  alarm — a chime from the freedesktop sound theme plus a desktop notification;
  a phase you skip into waits for you.

  Each to-do can carry a deadline, and its colour says how close that is: blue
  beyond a day, orange within a day, red within two hours or past it, green when
  done. These are the only fixed colours in the plugin — urgency is information,
  and information that changed meaning with the wallpaper would be a trap — and
  the words beside the stripe say the same thing, so colour is never the only
  signal. To-dos can be archived one at a time or all at once, and brought back.

  The list lives in `$XDG_STATE_HOME/omawidgets/todos.json`, the plugin's own
  directory, and is parsed as defensively as everything else the plugin reads.
  Adding needs a keyboard, which the desktop layer deliberately never takes, so
  it happens in the bar popup or the overlay and the desktop card is where
  things get ticked off.
- `addTodo`, `todos`, `pomodoro`, `startPomodoro` and `skipPhase` over IPC.

### Changed

- **The card list in the bar popup is a dropdown.** Six widgets of switches was
  most of the popup's height, and the list only grows. Turning one on keeps the
  order a drag established rather than resetting it.
- The Pomodoro durations and the number of to-do rows are in the popup, shown
  only when the card that uses them is switched on. The popup's layout controls
  moved into their own section along the way.

### Reverted

- **The AirPods marks are back to the previous drawing.** The single-path
  version was meant to union the housing and the stem without a seam, and side
  by side it was a wash at card size and worse at thirty pixels, where its
  thinner stem started to disappear. Reverted rather than kept for the sake of
  having changed it.

## [1.4.0] — 2026-09-21

### Added

- **An X on a hovered widget hides it.** Hiding lives on the widget itself rather
  than behind a keybind: nothing to discover, nothing to configure, and no chance
  of colliding with a binding Omarchy already uses. Hiding and switching the
  widget off in the bar popup are the same thing, so the popup's toggle follows.
- `omarchy-shell omawidgets cycleProfile`.

### Fixed

- **The compact power tile could not get back to Saver.** Tapping it clamped at
  the end of the list instead of wrapping, so Performance was a dead end. Tapping
  now cycles round; the popup's arrow keys still step and stop at the ends, the
  way arrow keys on a slider do.
- The battery and power tiles were missing the close button their neighbours had.

### Changed

- **The AirPods marks are drawn as proper silhouettes** — a head, an ear tip and
  a stem clearly narrower than the head, in one path each so the shapes union
  without seams. The previous marks were overlapping rounded rectangles that read
  as a blob. They also scale correctly now: the mark was being scaled about the
  middle of a box sized in screen pixels while its coordinates ran 0–100, which
  pushed it outside its own bounds and clipped it to a fragment at any size but
  one.

  The [omarchy-pods](https://github.com/thisisgm/omarchy-pods) plugin draws its
  marks from Apple's own product outlines taken from apple.com. That is a
  reasonable choice for that plugin, but not one worth copying into a separately
  published one, so these are original.

## [1.3.0] — 2026-09-21

### Added

- **Arranging the desktop.** Click a widget to select it, drag it to reorder, and
  hide it with a keybind. The others reflow around a dragged widget as it moves,
  and the new order is written to `shell.json` on drop. All of it is scriptable —
  `select`, `selectNext`, `moveSelectedForward`, `hideSelected` and the rest — so
  the desktop can be arranged from the keyboard as well as with a pointer.
  Selecting first also means a click no longer fires the widget underneath it: the
  first tap on the media tile selects, the second plays or pauses.
- A hidden widget comes back from the bar popup's card toggles.

### Changed

- **CPU, memory and GPU share one wide compact tile** instead of taking three
  squares. They are the three halves of "what is this machine doing", and reading
  them side by side beats hunting for them in a grid. The packer gained support
  for items that span more than one column to make room for it.
- **Compact tiles are one per widget rather than one per reading**, which is also
  what lets a single drag reorder both layouts.
- **Album art in compact is a small square** where the other tiles put their ring,
  with the track underneath and progress along the bottom of the cover. Art filled
  the whole tile before, which put the title on top of whatever the cover happened
  to be and stopped the tile matching the row it was in. The cover is masked to
  its corner radius, because `clip` follows the bounding box and not the radius.
- Packing, selecting, hiding and reordering are now shared by both layouts through
  one `PackedLayout`, rather than each layout arranging itself.

### Note

`SUPER + W` is Omarchy's **Close window**, bound in
`default/hypr/bindings/tiling.lua`. This plugin does not take it; the README
suggests `SUPER + ALT + W` for hiding a widget and shows how to rebind if you
want `SUPER + W` anyway.

## [1.2.0] — 2026-09-21

### Changed

- **The AirPods card is now a ring per part**, with its mark inside and the level
  underneath, the way Apple's own battery widget reads: left pod, right pod, case,
  side by side instead of three stacked bars. Charging breaks the ring at twelve
  o'clock. An AirPods Max gets one gauge and a headphone mark, since it has a
  single battery and no case.
- **The pod marks are drawn rather than set in a font.** No Nerd Font glyph is an
  AirPod, and the nearest candidates say "audio" without saying which bud — which
  is the one thing the card has to say. A few rounded rectangles mirror cleanly,
  so left and right are genuinely mirrored.
- **Compact tiles follow the same design**: a ring with the reading's mark inside
  and the value underneath, and the AirPods tile packs three rings plus an empty
  fourth into a two-by-two square. The previous compact tiles were a label, a
  number and a bar with a large empty space between them.
- **The full-size cards use the same full-circle ring** as the tiles, so a reading
  looks like itself in either layout. `RingGauge` is now `IconRing` with a label
  in the middle rather than a second implementation of an arc.
- CPU, RAM and GPU tiles have distinct marks; three of them were previously the
  same glyph or the wrong picture entirely.

### Fixed

- **Cards left a hole when laid out in more than one column.** A `Grid`'s rows are
  as tall as their tallest cell, so a short card beside the tall Performance card
  left a gap under it and the next card in that column started level with the tall
  one's bottom. Cards are now placed rather than tabulated: each goes to whichever
  column is currently shortest, which closes the gap and keeps the columns near the
  same length.
- Switching between the card layout and the tile layout left a queued
  `Qt.callLater` reaching for a relayout on a destroyed item. The coalescing now
  uses a timer, which belongs to the item and stops with it.
- The glyph test now also rejects an *escaped* BMP private-use value. It already
  caught a bare one, but `"\uF02CB"` is the same mistake written the other way
  round — four hex digits cannot express a supplementary-plane icon, so it is an
  escape for U+F02C followed by the letter B.

## [1.1.0] — 2026-09-21

### Added

- **A Now playing card**, over MPRIS. Title, artist, album, elapsed and
  remaining, album art, and the transport: previous, play/pause, next. It
  follows whatever player is actually playing — Spotify, a browser tab, mpv —
  and `preferredPlayer` pins it to one by name. Each button is enabled from the
  player's own capability flags, so a source that cannot skip shows the button
  dimmed rather than pretending. Control is a D-Bus call, not a subprocess.
- `omarchy-shell omawidgets nowPlaying`, `playPause`, `nextTrack` and
  `previousTrack`, for media keys and scripts.
- **Columns and tile size in the bar popup**, so compact mode can be arranged
  without editing `shell.json`.
- `albumArt`, `preferredPlayer`, `hideMediaWhenIdle`, `tileSize` and
  `tileRadius` settings.

### Changed

- **Compact mode is now a different layout, not a smaller one.** It was full
  cards with tighter padding, which barely saved anything — the Performance card
  alone carries three unrelated readings. Compact now draws one rounded square
  per reading: the single number it exists for, a label above it and a meter
  along the bottom edge. Tile corners come from `tileRadius` independently of the
  theme's own radius, so a square theme still gets rounded tiles.
- Compact defaults to two columns; a single column of small squares wastes the
  space a full card needs.
- The glyph test now rejects a bare BMP private-use character. Every icon here is
  nf-md, which lives in the supplementary plane and always arrives as a surrogate
  pair — so a lone BMP code unit is the exact signature of a five-digit `\uXXXXX`
  escape truncated to four, which renders as a real but entirely wrong glyph.
  It also rejects unexpected non-ASCII text characters, which is the other half
  of the same mistake.

### Fixed

- **The media card stayed empty while a player sat there with a title.**
  `Mpris.players.values` is a QML list: indexable, with a length, and not a
  JavaScript `Array`. Guarding with `Array.isArray` silently yielded an empty
  list. Player selection also had to start watching every player rather than the
  selected one — selection depends on whether a player has a title yet, so before
  the first one loads there is no selection to watch.
- Four glyphs were the wrong picture: the transport icons now use the same
  codepoints the stock Omarchy media widget does.

## [1.0.1] — 2026-09-21

### Fixed

- **Picking a position applied the previous pick.** The service read its settings
  from the host's `shell.barConfig` snapshot, which the shell re-pushes only when
  the plugin or widget registry changes — not when a setting is written. The bar
  widget now pushes its own injected settings to the service, which the bar host
  keeps current, so the cards move on the click that asked them to.
- **Top-anchored cards sat underneath the bar.** `ExclusionMode.Ignore` sets a
  layer-shell exclusive zone of `-1`, which asks the compositor to disregard
  every other surface's zone. The desktop windows now use `ExclusionMode.Normal`
  with a zero zone: they reserve nothing themselves but stay clear of the bar,
  on whichever edge it sits.
- **An invalid setting overwrote a valid one.** `write()` merged a raw change
  into an already-normalised object and persisted the result, so a value that
  failed validation reached `shell.json` and the next read replaced it with the
  default. The merged result is now normalised before it is written, and
  `setPosition` rejects an unknown position outright rather than falling back.

### Added

- `omarchy-shell omawidgets-bar position <name>` to move the cards from a script
  or a keybind.

## [1.0.0] — 2026-09-21

First release.

### Added

- **Performance card** — CPU load gauge with package temperature, a recent
  history strip, one bar per thread, memory, swap, and a GPU row that adapts to
  amdgpu, nvidia and i915/xe rather than assuming one of them.
- **AirPods card** — per-pod and case battery, charging and in-ear hints,
  listening mode and case lid, read from the librepods daemon's status file.
  Display only; the controls stay with `io.github.thisisgm.omapods`.
- **Battery card** — level, state, time remaining, charge and draw rate, cell
  health and cycle count, from UPower.
- **Power profile card** — Saver, Balanced and Performance as a segmented
  control, offering only the profiles the running daemon reported, and switching
  through `omarchy-powerprofiles-set` so the choice is remembered per power
  source.
- **Desktop surface** — layer-shell windows on `WlrLayer.Bottom`, one per
  screen, sized to their content and anchored to any of eight screen positions.
- **Overlay surface** — the same cards on a dimmed full-screen surface, summoned
  over IPC and dismissed with `Escape`.
- **Bar widget** — an icon plus a popup holding every setting, and the only
  write path to `shell.json`.
- **Zero-spawn sampling** — `/proc` and sysfs are read with Quickshell's
  `FileView`, timers stop whenever nothing is on screen, and AirPods, battery
  and the power profile are event-driven rather than polled.
