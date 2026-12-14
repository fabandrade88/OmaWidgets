# The cards, in detail

[← README](../README.md)

## Two ways to read them

**On the desktop.** The cards sit on a Wayland `bottom` layer: above the wallpaper,
below every application window. They are there when you look at the desktop and
out of the way when you are working. The window is sized to the cards and
anchored to one corner, so the rest of your wallpaper keeps its own
double-click-to-change-background behaviour. On the [tile grid](#tile-grid) the
window covers the screen instead, and takes input only where a tile is.

**As an overlay.** The same cards, side by side on a dimmed full-screen surface,
summoned by a keybind and dismissed with `Escape` or a click outside them. One
layout, one set of readings, two ways to look at them.

Everything on a card works there: the transport, the profile segments, ticking
a to-do off, the archive. Typing needs the field clicked first — the overlay
dispatches keys of its own until something on a card takes the keyboard, and
gets them back when `Escape` lets the field go.

<p align="center">
  <img src="overlay.png" alt="The summoned overlay" width="760">
</p>

## Options on the card

Calendar, Clock, Weather, Photos and Shortcuts have options of their own. Hover
one and a gear appears in its corner; press it, or right-click the card, and the
card turns round to show them: the calendar folder and how many days ahead,
the other time zones, the place for the weather, the folder of pictures, which
shortcut buttons to show. A field turns red, and says why, on anything the
setting cannot hold, and nothing is saved until it can. Enter or the check
saves; Escape turns the card back. While arranging, right-click resizes a tile
instead, and the gear still works.

The same rows are in each card's section of the bar popup. The card does not
write them itself: it asks the bar widget, the plugin's only writer, which
takes only these cards' own keys.

## Compact mode

Compact is a different layout, not a smaller one. Each widget becomes a rounded
square: a ring with its mark inside and the reading underneath, the way iOS and
macOS draw a battery widget.

Performance keeps its three readings together in one wide tile — CPU, memory and
GPU are the three halves of "what is this machine doing", and reading them as
three squares scattered through a grid is worse than reading them side by side.
The AirPods tile packs its rings into a two-by-two. The media tile puts the cover
where the others put their ring, with the track underneath and progress along the
bottom of the art.

<p align="center">
  <img src="tiles.png" alt="Compact tiles" width="300">
</p>

Tile corners are rounded from `tileRadius`, independently of the theme's own
corner radius: a theme with square corners still wants its small tiles rounded,
and that softness is the whole visual idea. Everything else — colour, border,
type — still comes from the theme.

The columns and tile size are in the bar popup, and compact defaults to two
columns because a single column of small squares wastes the space a full card
needs. The summoned overlay always shows the full cards: it has the whole
screen, so there is nothing to compact.

## Tile grid

Off by default, and switched on with **Tile grid** in the bar popup. The full
cards become tiles on a grid of cells that covers the screen, like the tiles of
an old start menu. Every card has a fixed size, four cells wide (exactly one
card) and this many tall:

| Card | Cells (wide × tall) |
|---|---|
| Performance | 4 × 5 |
| To-do | 4 × 6, and the list scrolls inside it |
| Battery, AirPods | 4 × 3 |
| Power profile, Now playing | 4 × 2 |

A tile's height counts the gaps it spans, so battery over power, or AirPods over
now playing, ends exactly where Performance does, and the edges line up.

**Drag a tile to any free cell.** Empty cells stay empty, so gaps can be left on
purpose. Dropping it on other tiles pushes them straight down; while you drag, a
marker shows where it will land and the others show where they will go, and
moving on lets them slide back. Let go off the board — over the bar, say — or
where a push would send a tile off the bottom of the screen, and everything
goes back. `moveSelectedLeft`, `Right`, `Up` and `Down` do the same from a
keybind, one cell at a time.

Positions are saved in cells, in the `tiles` setting, so another resolution only
changes how many cells fit, and a tile that would fall off a smaller screen is
pulled back inside. A card with no saved cell, or whose cell is taken, goes to
the first free spot, starting from the corner in `position`. A hidden widget, or
Now playing while nothing plays, keeps its cell and comes back to it.

The board covers the screen but only takes clicks on the tiles, so a
double-click on the empty wallpaper still opens the background picker. The cell
height follows what the cards need at the theme's font size, so a larger font
makes taller cells rather than clipped cards.

**Right-click a tile to change its size.** Each card offers a medium size, the
one in the table above, and some offer more:

| Card | Small | Large |
|---|---|---|
| Performance | 4 × 2, the compact tile's three rings | 8 × 5, a graph twice as wide |
| To-do | 2 × 2, the Pomodoro ring and the count | 4 × 9, a longer list |
| Now playing | 2 × 2, the cover and a progress line | 4 × 5, the full card with the album |
| Battery, AirPods, Power profile | 2 × 2, the compact tile | — |

A small tile is that card's compact-mode tile. A tile that grows pushes what it
now covers straight down, the same as a drop; if that would push something off
the screen, it moves to the first spot with room for it instead, and if there is
none it keeps its size. Sizes are saved in the `sizes` setting, and
`resizeSelected` does the same from a keybind.

At medium, Power profile and Now playing take their compact look:
the profile's one-line description and the album line are left out. The
summoned overlay shows the same board at the same cells; to do that it keeps
clear of the bar the way the desktop does, so the bar is not dimmed. Compact
mode takes precedence over the grid, and `columns` and `todoRows` apply only
outside it.

## The cards

<p align="center">
  <img src="cards.png" alt="All six cards: performance, to-do, power profile, battery, now playing and AirPods" width="560">
</p>

### Performance

A gauge for CPU load with the package temperature under it, a strip of recent
history, and one bar per thread. Then memory, swap when any is in use, and the
GPU.

The GPU row is where hardware honesty matters. The three driver families expose
completely different things:

| | utilisation | temperature | clock | VRAM |
|---|---|---|---|---|
| **amdgpu** | `gpu_busy_percent` | own hwmon sensor | hwmon | `mem_info_vram_*` |
| **nvidia** | `nvidia-smi` | `nvidia-smi` | `nvidia-smi` | `nvidia-smi` |
| **i915 / xe** | *none available* | shares the CPU package sensor | `gt_act_freq` | shared with system RAM |

Intel exposes no busy counter in sysfs. `intel_gpu_top` can produce one, but
only with `CAP_PERFMON` or a relaxed `perf_event_paranoid` — a privilege no
shell plugin should ask you to grant. So an Intel card shows the clock it is
actually running at, marks a shared temperature sensor as `soc`, and says in
one line why there is no percentage. It does not invent one.

### Now playing

Title, artist, album, elapsed and remaining, and the transport: previous,
play/pause, next. It follows whatever MPRIS player is actually playing —
Spotify, a browser tab, mpv, anything that speaks the protocol — and
`preferredPlayer` pins it to one by name when you would rather it did not
wander.

Each button is enabled from the player's own capability flags, so a source that
cannot skip — a live stream, most podcasts — shows the button dimmed and inert
rather than pretending. Album art fills the tile in compact mode and sits beside
the track on the full card.

Control is native: Quickshell speaks MPRIS directly, so skipping a track costs
one D-Bus call, not a subprocess.

### To-do, with a Pomodoro clock

The two are one card because they are one activity: you run a focus round *at*
something. The clock is on top — a ring that fills as the phase runs, because a
ring draining to nothing looks like a failure state at a glance — and the list
is under it, sorted by how nearly late each item is.

Focus is 25 minutes, the short break 5, the long break 15, and a long break
arrives every fourth focus round. All four are settings, because that is a
convention rather than a law.

The three phases sit under the ring as buttons, each showing its length, so a
long break is one press rather than four completed rounds. The phase showing is
the one highlighted, and pressing it starts or pauses it.

When a phase ends an alarm sounds — a chime from the freedesktop sound theme,
and a desktop notification — and the next phase is loaded and waits for you.
Switch **Chain the rounds** on if you would rather it started by itself.

Each to-do can have a deadline, and its colour says how close that is:

| | |
|---|---|
| **Blue** | More than a day out |
| **Orange** | Within a day |
| **Red** | Within two hours, or past it |
| **Green** | Done |

These four are the only fixed colours in the plugin — everything else is themed.
Urgency is information, and information that changed meaning with the wallpaper
would be a trap. The words next to the stripe say the same thing, so the colour
is never the only signal. The card's own accent follows the most pressing
deadline in it, so a glance at the desktop says whether anything needs you.

<p align="center">
  <img src="todo.png" alt="The to-do card with a running Pomodoro round, and the compact tile beside it" width="560">
</p>

A to-do longer than the card is wide is elided to one line; clicking it unfolds
the rest, and clicking again folds it back.

Done to-dos can be archived one at a time or all at once, and brought back from
the archive later. The list lives in
`$XDG_STATE_HOME/omawidgets/todos.json` — see
[Running someone else's code](SECURITY.md#running-someone-elses-code).

Adding a to-do needs a keyboard, and the desktop layer refuses one by default —
that is what stops a desktop widget stealing keys from the window you are working
in. So the desktop card has a **+** button: pressing it opens the composer *and*
asks the compositor for the keyboard, and closing it gives the keyboard straight
back. The overlay and the bar popup already have one, so there the composer is
simply there.

Type the to-do, and optionally a date and a time. Leave the time out and it is
due at the end of that day; leave the date out and it has no deadline at all.
`Escape` closes the composer, and on the desktop adding one closes it too — the
card goes back to its **+** and the keyboard goes back to your window.

Dates are **DD-MM-YYYY** and the clock is **24-hour** by default; `dateFormat`
and `timeFormat` change both, and the placeholders, the parsing and every
deadline shown on the card follow. Parsing is done by the plugin rather than by
Qt's locale parser, so what the field accepts follows the setting rather than
whatever locale the session happens to have — and separators are interchangeable,
so `30/09/2026` is accepted whichever one the format asked for. `6pm`, `18:00`,
`1830` and `18.30` all read as six in the evening.

### AirPods

A ring per part with its mark inside and the level underneath — the left pod, the
right pod and the case — so the pair and the case are read side by side rather
than as three stacked bars. Charging breaks the ring at twelve o'clock. In compact
mode the same rings pack into a two-by-two square.

The marks are drawn here rather than taken from a font or from a vendor's
artwork. No Nerd Font glyph is an AirPod, and the nearest candidates say "audio"
without saying *which* bud — the one thing these marks exist to say. The
[omarchy-pods](https://github.com/thisisgm/omarchy-pods) plugin solves it with
Apple's own product outlines lifted from apple.com, which is a reasonable choice
for a plugin but not one worth copying into a separately published one. These are
original silhouettes: one path each, so the head, the ear tip and the stem union
cleanly instead of showing seams where overlapping rectangles meet, and the pair
is genuinely mirrored rather than one picture used twice. An AirPods Max has a
single battery and no case, so it gets one gauge and a headphone mark.

Per-pod and case battery, charging and in-ear hints, the listening mode and the
case lid, all read from the status file the
[librepods](https://github.com/kavishdevar/librepods) daemon publishes at
`$XDG_STATE_HOME/librepods/status.json` — the same file the
[AirPods plugin](https://github.com/thisisgm/omarchy-pods) reads.

**This card displays and does not command.** Listening mode, ear detection,
Conversation Awareness and the rest belong to `io.github.thisisgm.omapods`,
which owns the write path to the daemon. Two panels racing each other's
optimistic writes for one device would be worse than one panel that reports.

The card hides itself when nothing is reporting, so a machine with no AirPods
does not carry a permanent empty card. There is no polling: the daemon rewrites
the file on change and the plugin watches it.

### Battery

Level, what the battery is doing, and how long that leaves — the answer to "how
long have I got" as the headline, with the charge or draw rate, cell health and
cycle count underneath. Everything comes from UPower, which is signal-driven,
so this card costs nothing while it sits there.

### Power profile

Saver, Balanced and Performance as one segmented control. Only the profiles the
running `power-profiles-daemon` actually reported get a segment; a machine
without it shows a line saying so rather than three buttons that would do
nothing.

The compact tile has one gesture, so tapping it cycles and wraps round: Saver,
Balanced, Performance, Saver again. The popup's arrow keys step and stop at the
ends instead, the way arrow keys on a slider do.

Switching goes through Omarchy's own `omarchy-powerprofiles-set`, so your choice
is remembered per power source exactly as the stock power panel remembers it —
set Performance on AC and Saver on battery, and Omarchy restores each one when
you plug and unplug.

## The cards added since

Off by default: an update never puts a new card on anyone's desktop. Switch each
on under **Cards** in the bar popup, and its options appear in a section of
their own below.

### Calendar

What is coming up, from the `.ics` files on your disk: the next event large,
with a countdown and its place, and the ones after it by day. It reads files and
never the network, so whatever syncs them —
[vdirsyncer](https://github.com/pimutils/vdirsyncer), a calendar export, a mail
client — stays your choice and runs outside the plugin.

`calendarPath` names the folder; left empty, the card looks in
`~/.local/share/calendars`, `~/.calendars`, `~/.local/share/khal` and
`~/.local/share/evolution/calendar`. Files are read up to four folders deep, one
per event or a whole calendar in one. `calendarDays` sets how far ahead it
looks, from 1 to 31 days.

Repeating events are expanded — daily, weekly on chosen days, monthly and
yearly, with an interval, a count or an end date, skipped dates, and single
occurrences that were moved or retitled. A time pinned to another time zone is
read as your local time, which is right for a calendar kept in your own zone
and an hour or more off for one that is not: the card carries no time zone data.

The files are listed and read by `scripts/omawidgets-calendar`, under ceilings
none of which is advisory: four folders deep, regular files only (a FIFO would
hang the read), no file over 512 KB, no more than 4,000 files or 4 MB in all,
and ten seconds. A symlink inside a calendar folder is not followed.

On the grid the calendar is 4 × 4, 2 × 2 small (the next event's time and title)
or 4 × 7 large, a week's agenda. `omarchy-shell omawidgets nextEvent` prints the
next event for a status line.

### Notes

Sticky notes: free text on the desktop. The card lists your notes by their
first line, with when each last changed, the most recent at the top; a press
opens one, and the arrow goes back to the list. **+** starts a new one and puts
you straight into it, the pencil edits the one open, the folder button opens
where they are kept, and the bin moves the one open to the Trash (it asks for a
second press first). A note is read-only until you press the
pencil; writing needs the keyboard, which the desktop layer only takes while
something asks for it, so the pencil asks and the check, Escape or a click
anywhere else gives it back to the window you were in. What you type is saved a
moment after you stop, and a new note that never gets a word is not kept.

Each note is a Markdown file in `$XDG_STATE_HOME/omawidgets/notes/`, next to
the to-do list and never in `shell.json`, so they can be edited, synced or
backed up like any text files. New ones are named by when they were made
(`note-20261202-143005.md`); a `.md` file you put there
yourself shows up too, within half a minute, if its name is plain letters,
digits, spaces, dots, dashes and underscores. The card titles a note by its
first line, without the `#`. Up to 100 notes are listed. The single
`notes.txt` of earlier versions is moved into the folder as `notes.md` the
first time. Whatever is in a note is shown as plain text, Markdown included: line endings
are normalised, control characters other than newline and tab are dropped, and
a note is at most 20,000 characters. A longer one, or a file over 64 KB, is
shown but not editable on the card, and never written over. Opening a note and
going back writes nothing: only what you type is saved.

A note you edit somewhere else (another editor, Syncthing, Nextcloud) shows
the new version on the card as long as you have nothing unsaved in it. If it
changes while you are typing, the card does not write over it: your words go
to a copy beside it, `<name>-conflict.md`, which the card opens and labels
"<name> changed elsewhere; yours is here". Both versions stay, to merge by hand.
The same holds while the editor is open with everything saved, on any card:
it keeps the text it began with, and a change made elsewhere meanwhile is
never written over, even one that makes the note too large or not text. A
note that is not UTF-8 text, or that holds the replacement character U+FFFD,
is shown but not editable. On a network or cloud mount (FUSE) that offers no
way to put a file in place without replacing another, an existing note cannot
be saved safely: the card keeps your words, marked unsaved, rather than risk
overwriting a change made elsewhere. Saving writes the
whole note as the card shows it, so invisible characters (zero-width joiners,
direction marks, soft hyphens, control characters) are dropped from all of
it, not only from what you typed.

`omarchy-shell omawidgets appendNote "Call the dentist"` adds a line to the note
shown without opening anything, `newNote "text"` starts one, `note` prints the
note shown and `notes` lists their files. On the grid it is 4 × 4, 2 × 2 small
(how many lines, and the title) or 4 × 7 large.

### Disks & network

How full each disk is, and how fast the network is going: the two readings the
performance card leaves out, and the ones the popular Mac menu-bar monitors
are installed for.

Each filesystem on a real disk gets a row with how full it is and what is
free — the root first, then home, then removable drives by name. A device
mounted in several places, as btrfs subvolumes are, is one row. Memory and
virtual filesystems, `/boot`, snaps and container storage are left out. The
numbers come from `df`, run once a minute with a constant argument list, for
local filesystems only (`-l`, so a network mount that stopped answering is
never asked) and under a five-second timeout.

Download and upload are read from `/proc/net/dev` on the sampling interval, no
process involved, with a short history under each. Loopback, container bridges
and VPN tunnels are left out: a tunnel's traffic already crossed the physical
interface once, and counting both would count every byte twice.

On the grid it is 4 × 4 with two disks, 2 × 2 small (the first disk's ring and
the download rate) or 4 × 6 large with all of them. `disks` and `network` print
the same readings over IPC.

### Clock

The time here on a face and in figures, the date and the ISO week, and the same
moment in up to four other places — the widget every Mac desktop starts with.

Other places come from `clockZones`, a list of IANA names such as
`Asia/Tokyo`. Each row says the city, how far it is from here and whether it is
already tomorrow or still yesterday there. The shell's JavaScript has no time
zone data, so `scripts/omawidgets-zones` asks the system's tzdata for each
zone's offset: when the zones change and then on the hour, which is when
daylight saving starts or ends. A name is checked against the shape of an IANA
name twice — when settings are read and again in the helper — and must be a
file under `/usr/share/zoneinfo`; it reaches `date` only as `TZ=`, never on a
command line, and is never echoed back.

The clock redraws once a minute, on the minute, or once a second with
`clockSeconds`. On the grid it is 4 × 3 with one other place, 2 × 2 small (the
time, with the ring running round the hour) or 4 × 5 large with all four.
`worldClock` prints each zone and its offset in minutes over IPC.

### Weather

The temperature now, what it feels like, wind and humidity, and the days
ahead with their lows, highs and chance of rain.

Where is up to `weatherLocation`, which takes one of three things:

- **Nothing** (the default): the city of your time zone, from the system's own
  tzdata — `Europe/Lisbon` is Lisbon. Nothing is asked of anyone to find it,
  and the place is never guessed from your IP address. A zone with no city,
  such as `UTC`, asks you to type one.
- **A city and its two-letter country code**, such as `Porto, PT` or
  `Springfield, US`. The code is optional: `Porto` alone works, but picks the
  best-known place of that name, so a name shared by several cities needs it.
  It is looked up once with Open-Meteo's geocoding, and the card's title shows
  the place found, with its country. The answer is kept in memory, so the
  name is looked up again after the shell restarts or when you change it.
- **A latitude and longitude**, such as `52.52,13.41`, used as they are.

The forecast comes from [Open-Meteo](https://open-meteo.com), which needs no
key and no account. What it is sent is the latitude and longitude, rounded to
two decimals (about a kilometre), and the units. `weatherPlace` replaces the
title with a name of your own and is never sent.

The request goes through `scripts/omawidgets-fetch` like every other fetch:
curl stops the answer at 32 KB and eight seconds, and every field of it is
checked for type and range before it is shown. It is asked every thirty
minutes while the card is on screen, and when the place or units change; a
forecast younger than fifteen minutes is kept when the card is hidden and shown
again. `weatherUnits` is `metric` or `imperial`.

On the grid it is 4 × 4 with three days, 2 × 2 small (the temperature, with the
ring showing where it sits between today's low and high) or 4 × 6 large with
the week. `weather` prints the temperature, WMO code and place over IPC.

### Photos

A picture from a folder of yours, changing every few minutes in a shuffled
order that shows each one before any repeats. Click it for the next.

The folder is `photosPath`, or `~/Pictures` when that is empty, searched three
levels deep for JPEG, PNG, WebP, GIF and BMP files under 16 MB — hidden files
and folders, symlinks below it and names with control characters left out, at
most 2000. `scripts/omawidgets-photos` does the listing, once when the card
comes on and every thirty minutes.

No picture reaches the Image as it sits in your folder. Each one is copied by
`scripts/omawidgets-fetch local-image`, the same path album art takes: a
regular file, read under a timeout, gated on its magic bytes and on the size in
pixels it declares (at most 8192 a side and 16 megapixels), and copied into
your runtime directory. A picture it refuses is skipped for the next. The copy
is decoded at the size it is drawn, with its EXIF rotation applied.

`photosMinutes` is how long each one stays, 1 to 1440. On the grid it is 4 × 4,
2 × 2 small (the picture in place of a ring) or 8 × 6 large. `photo` prints the
path shown and `nextPhoto` steps on, over IPC.

### Shortcuts

A few buttons for the things people reach for — a terminal, the browser, a
screenshot, the lock, night light — each one an Omarchy command.

What a button may run is a fixed table in `model/Shortcuts.js`, fifteen
entries, each an Omarchy script under `$OMARCHY_PATH/bin` with its arguments
written in the table. The `shortcuts` setting only chooses which of those ids
to show, up to eight, in order; an id that is not in the table is dropped, and
nothing in any setting can name a command, a path or an argument. The ids are
`terminal`, `browser`, `files`, `editor`, `screenshot`, `record`, `lock`,
`nightlight`, `awake`, `silence`, `background`, `theme`, `emoji`, `keys` and
`menu`; the popup has a switch for each.

On the grid it is 4 × 3, 2 × 2 small (one button: the first shortcut) or 8 × 2
large, all of them in one row. `shortcuts` lists the ids shown and
`runShortcut <id>` runs one, over IPC.
