# What it costs, and what it can reach

[← README](../README.md)

## What it costs

Measured on this machine, as a percentage of one core, taking the lowest of five
samples because a busy desktop makes any single reading meaningless:

| | |
|---|---|
| Plugin enabled, cards hidden | **+0.0** points over the shell alone |
| Six cards on the desktop, 2s interval | **+4.5** points |
| Six cards, 500ms interval | +30 points |

The first row is the design working: with nothing on screen every timer is
stopped, and the plugin is indistinguishable from not having it installed. The
third is why the interval has a floor — the cost is per update, so a quarter of
the interval is four times the work.

Getting the middle row from 7.5 to 4.5 was one change: the progress rings no
longer animate their sweep. Easing an arc re-tessellates it on every frame, and
with six rings on screen that was 2.6 points — more than a third of the plugin's
entire cost — to soften a change that happens every two seconds and reads
perfectly well as a step. Switching the rings to Qt's cheaper geometry renderer
would have saved another 0.6, and was rejected: it is visibly jagged at these
sizes.


The sampling loop **spawns no processes**. Quickshell's `FileView` reads
`/proc/stat`, `/proc/meminfo`, `/proc/loadavg` and the sysfs nodes directly, and
each file reports its contents back asynchronously as it loads — so nothing
blocks the UI thread and no reading is ever taken from a stale cache.

Three things follow from that:

- **Nothing visible, nothing sampled.** Every timer is gated on a surface
  actually showing a card. Turn the desktop cards off and the plugin samples
  nothing until you summon it. Two things do stay running, both idle until
  something happens: the power-profile watcher below, and the notes service,
  which has a file to save to when `appendNote` is called.
- **One instance, one set of timers.** The bar widget, the desktop cards and the
  overlay all read from a single service, however many of them are open.
- **Event-driven where possible.** AirPods state arrives by inotify, battery by
  UPower signals, and the power profile is re-read on an AC transition, on our
  own write, and when the daemon announces a change made elsewhere. None of it
  is polled.

The exceptions are stated plainly: one `bash` invocation at startup to discover
where this machine keeps its sensors, one `busctl` call (about 6ms) when the
power profile could have changed, and — on NVIDIA only, and only while a card is
on screen — `nvidia-smi`, because NVIDIA publishes nothing in sysfs. The cards
added since 1.10 bring their own, each only while its card is switched on and
on screen: `df` once a minute for disks, the calendar helper every five
minutes, the time zone helper once an hour (for the clock's zones, and for the
weather's place when none is typed), and the photo helper every thirty
minutes plus one copy per picture shown. Each runs under a timeout. The notes
card lists its folder with its own helper (one level, regular files, the first
2 KB of each, under timeouts and a count) at startup and every thirty seconds while it is on screen, and
runs `gio trash` or `xdg-open` only when you press its buttons, with the path
as an argument and only when it is absolute. Following a power profile changed
elsewhere is one `gdbus monitor` on the system bus, always running and idle
until the daemon announces a change. It is started again if it exits — after
5 s, 30 s and 5 minutes, then no more — and the profile it reports is one of
the three known names or nothing. A spoofed announcement does not reach it:
`--dest` filters by sender, and only root may own the daemon's bus name.

## Running someone else's code

Omarchy plugins run unsandboxed inside your long-lived shell process, with your
permissions. That is true of this one too, so here is exactly what it does.

**It reads.** `/proc/stat`, `/proc/meminfo`, `/proc/loadavg`, hwmon and thermal
sensors, the GPU's sysfs nodes, the battery's cycle count, the librepods status
file, and MPRIS metadata over the session bus. If you switch on the cards that
need them: `/proc/net/dev` and `df` for disks and network, `.ics` files for the
calendar, and the pictures in your photo folder. All of it read-only.

**Everything it writes is yours, and there are seven of them.** Its own to-do
list, at `$XDG_STATE_HOME/omawidgets/todos.json`, in the plugin's own directory,
created on first run with mode 0700. When it last checked for a new version, at
`$XDG_STATE_HOME/omawidgets/update.json`. Fetched covers, forecasts, photo copies and manifests, under
`$XDG_RUNTIME_DIR/omawidgets/`, pruned by age and by count. The notes card's
notes, as `.md` files in `$XDG_STATE_HOME/omawidgets/notes/` (also 0700); a
deleted note goes to the desktop's Trash through `gio trash`, never `rm`. Its own entry in
`~/.config/omarchy/shell.json` when you change one of its settings — never the
file itself: the write goes through the host's `updateEntryInline`, which owns
the file and re-imposes the entry's `id`. And playback, when you press
a transport button — a `Next`, `Previous` or `PlayPause` call to the player you are
already listening to, and only when that player reports it supports it. And the
power profile, and only through Omarchy's own
`omarchy-powerprofiles-set`. The profile name passes two gates before it reaches
an argument vector: it must be one of the three names `power-profiles-daemon`
defines, and it must appear in the list the running daemon reported for your
machine. Anything else yields an empty string and no command is built.
[`tests/input.test.js`](../tests/input.test.js) asserts this against command
substitutions, shell separators, newlines, flags and case variants.

**The shortcuts card runs Omarchy commands, from a table, when you click.**
What a button may run is fifteen entries in `model/Shortcuts.js`, each an
Omarchy script under `$OMARCHY_PATH/bin` with its arguments fixed there. The
`shortcuts` setting only chooses ids from that table; an unknown id builds no
command, and no setting can name a command, a path or an argument.
`$OMARCHY_PATH` itself is used only if it is a plain absolute path with no
`..`. The `runShortcut` IPC verb goes through the same table. Nothing runs on
a timer. [`tests/shortcuts.test.js`](../tests/shortcuts.test.js) asserts this
against commands, paths, shell and prototype names.

**It asks for no privileges.** No sudo, no polkit, no capabilities, no
`perf_event` access, no setuid helper. If a reading needs a privilege, the
plugin does without the reading.

**It talks to the network in three places, and you can turn each off.** The
update check reads this repository's published `manifest.json`, at most once a
day; album art is fetched when the player publishes a remote URL; and the
weather card, if you switch it on, asks Open-Meteo every thirty minutes while
it is on screen. `updateCheck: false` stops the daily
check; `albumArt: false` stops art entirely, local files included; the weather
card is off by default and sends only a latitude and longitude, rounded to
about a kilometre, and the units. With `weatherLocation` empty, that place is
the city tzdata names for your time zone, read on this machine; typed
coordinates are sent as they are; a city name is sent once, to Open-Meteo's
geocoding service, to find its coordinates. The answer is kept in memory, so
the name is sent again after the shell restarts, when you change it, and when
an earlier lookup failed. The place is never guessed from your IP address.
Open-Meteo, like any server, also sees your IP address and curl's default
`User-Agent`, and is asked to give times in the zone it places you in. Neither setting disables an explicit request:
the popup's **Check now** button and the `checkForUpdate` IPC verb both ask
outright, which any process on this machine can call — asking on a timer and
asking because someone asked are different things.

**None of them happens inside the shell process.** Nothing in QML can bound a
response: Quickshell's `XMLHttpRequest` exposes no timeout, and its size can
only be inspected once Qt has buffered it — with `responseType =
"arraybuffer"` not until the body is complete, and even for text not until the
first readable moment, which on a fast producer was measured carrying 1.5 MB
against a 64 KB cap. A check that runs after the memory has been taken is not a
limit.

So every fetch runs in [`scripts/omawidgets-fetch`](../scripts/omawidgets-fetch),
where curl can stop at the socket:

| | |
|---|---|
| `--max-filesize` | refuses a response whose declared length is over the cap |
| `head -c` | cuts an undeclared or chunked body at the cap, killing curl with `SIGPIPE`, so the producer stops at cap + 1 |
| `--max-time` | bounds a server that sends slowly, or not at all |
| size == cap | the file is discarded: a truncated answer is not a short one |
| `--proto` and `--proto-redir` | http(s) only, on the first request and on every redirect; a request that began on https may only be redirected to https |

The caps are 64 KB for the manifest, 32 KB for a forecast, 1 MB for a cover and 16 MB for a local photo. The URL and the
destination are arguments, never a shell string; both are validated in the
script as well as by the caller; the destination must be inside
`$XDG_RUNTIME_DIR/omawidgets/`; the temporary file is created with `mktemp`, so
a predictable name cannot be pointed somewhere else by a symlink; and fetched
files are pruned by age and by count, so a player rewriting its artwork in a
loop cannot fill a tmpfs.

**Local covers go through the helper too, and that is not paranoia.** Qt runs
one image-reader thread per QML engine and the shell is one engine, so a path
whose `open()` blocks — a FIFO with no writer is enough — parks that thread for
good and takes every other image in the shell with it: bar icons, tray icons,
notification images, the lock screen. No timeout, no error, no recovery short
of restarting the shell, and the URL that does it is one D-Bus property from
any application on the session bus. So a `file://` cover is copied by the same
helper, which refuses anything that is not a regular file and reads it under a
timeout.

What reaches QML is therefore always a file this plugin wrote, small, and read
through the same `GuardedFile` that bounds every other file it reads. What that
file *is* gets decided three times by one rule: the helper checks the magic
bytes, the helper checks the dimensions the file declares — over 8192 a side is
refused, since a small file can ask a decoder for an enormous canvas — and the
bytes are checked again in QML before a decoder sees them. An HTML error page
served as `image/png` never reaches one. SVG is refused as a document with
scripting rather than a picture. Decoding is bounded again at 256 pixels a
side, and beyond that by Qt's own allocation limit.

Photos are the exception on two counts, by choice. A copy is not re-read in
QML: pulling up to 16 MB through a `FileView` to check bytes the helper has
already checked would cost more than it protects, so the helper's magic-byte
and dimension checks are the gate. And a photo is decoded at the size the card
draws it, about one and a half times its width, rather than at 256 pixels.
Only the two newest copies are kept, since each can be 16 MB of a tmpfs that
lives in RAM.

**Where those URLs may point is not a privilege boundary.** A cover URL comes
from a process on your own session bus, and the fetch runs as you — a process
that can publish an MPRIS URL can already make the request itself. What matters
is that the answer cannot cost the shell unbounded memory or time, and cannot
become anything but a picture.

**Measured, not asserted.** `tests/fetch.sh` stands up a server written to be
hostile and runs 32 cases against the helper on every test run: a 256 MB
chunked flood, a declared 50 MB body, a body exactly at the cap, headers
followed by silence, a redirect loop, a redirect off http(s), an HTML page
served as `image/png`, a PNG declaring 20000×20000, a `file://` URL, a command
substitution and a backtick in a URL, a cap that is not a number and one above
the hard ceiling, destinations outside the runtime directory and ones that try
to climb out of it, a local FIFO, a local directory, a character device, twelve
fetches in a row to check the pruning, and a cancellation to check that the
download dies with it. `tests/prune.sh` checks that photo copies are pruned
harder than the rest.

Through the real components in a running shell, each hostile case renders
nothing and leaves the shell's RSS unchanged, 200 artwork changes in two
seconds coalesce into a single fetch, and a cover that blocks on open no longer
stops anything else loading — six of six queued images still arrive, where one
of six did before.

**It does not update itself.** The popup's **Update** button opens a terminal
running Omarchy's own `omarchy plugin update <id>`, which shows a diff of what
would change and asks before touching the checkout. That review step is the one
guarantee the installer makes, and a plugin that quietly replaced its own code
would be taking it away. The id is re-validated against the same shape
`omarchy-plugin-validate` enforces before it reaches a command line.

Of the three network contacts, album art needs a word more. Art from a streaming player is a URL on that service's
CDN, and showing it means fetching it — Spotify's art lives at `i.scdn.co`. Set
`albumArt` to `false` and no art is loaded from anywhere; local players'
`file://` art is unaffected by that request either way. The URL's scheme is
checked before it reaches an image, so `https`, `http` and `file` are accepted
and a `data:` blob or a `javascript:` string is dropped.

Nothing else in the codebase opens a connection: no telemetry, no analytics, and
nothing that reports anything about you anywhere.

For what it is worth, Omarchy's own media widget binds art URLs the same way, so
leaving this on adds no exposure your shell did not already have.

**It has been attacked on purpose.** `tests/security.test.js` and
`tests/hostile.test.js` push command substitutions, shell separators, option-
looking strings, path traversal, oversized values, prototype-pollution keys and
bidirectional overrides through every input the plugin reads — over 500
assertions across the profile allowlist, the probe's paths, MPRIS metadata, the
librepods file, the to-do file, calendar invites, notes, picture names, mount
points and `shell.json`, every setting included. The same payloads were then written to the
real files on a running shell: nothing executed, nothing crashed, and `<b>bold</b>`
rendered as the six characters it is.

Two findings came out of it. Bidirectional override characters
(U+202A–202E, U+2066–2069) were being rendered: a to-do reading `GNIHTEMOS`
displayed as `SOMETHING`, which is the Trojan Source trick. They are stripped
now, everywhere foreign text is accepted — including, since the cards added in
1.11, calendar titles and places, notes, picture names, mount points and the
weather's place name — and a path containing one is refused rather than
cleaned into a different path. And a file large enough to matter is
refused before it is turned into a string — Quickshell's `FileView` has no way to
bound a read, so an oversized file is detected by its byte length and then not
re-read on every change, which stops a daemon rewriting a huge file from
compounding the cost.

**It treats every input as hostile.** Everything it reads is text written by
another process — a kernel that renamed a field, a daemon caught mid-write, a
`shell.json` edited by hand, an AirPods name chosen on someone's phone, its own
to-do file after someone edited it. Each one
goes through a typed parser that clamps ranges, strips control characters, caps
lengths, and falls back rather than throwing — a setting holding an object
where text or a number belongs included.

**The calendar cannot stall the shell.** Repeat rules are expanded in the
shell's own JavaScript, so their cost is the shell's. Rules are skipped ahead
by arithmetic rather than walked from their start, every event in a file shares
one budget of 20,000 periods, and the expansion runs only when the files or the
day change — the minute tick only drops what has ended. Five thousand monthly
rules from 1900 took about 45 seconds before this and take about 135 ms now,
once; `tests/calendar-limits.test.js` holds it there. The dates a series skips
and the occurrences edited into events of their own are looked up in sets
rather than scanned, only those near the window are kept, at most 500 per
event or UID and 10,000 skipped dates in all, and a property line over 8 KB
(32 KB for EXDATE) is not read. Files built from these — one UID shared by
thousands of series and edits, hundreds of events skipping hundreds of dates
each, megabytes of long lines — take about 100 ms each under the shell's own
engine; `tests/calendar-overrides.test.js` holds the sizes.

**Opening a note never writes it.** Only what is typed in the card is saved,
and only into the note it was typed in: if another note is opened under the
editor, editing stops. A note longer than 20,000 characters, or over 64 KB, is
shown and never written over, since saving would cut it short. `appendNote`
and `newNote` wait while a note is being typed into, and `newNote` refuses once
a hundred notes are listed. A note deleted while it is being saved is sent to
the Trash once that save lands, so it cannot come back, and deletes go to the
Trash one after another. A save that fails keeps its words until the shell restarts, whichever note is
open by then: the note shows them, says it could not save, and tries again
when it is left or typed in, never in a loop. A new note whose name another
file already has is never read from that file; it takes a name not tried yet,
ten at most. Saved
notes are mode 0600, and a save replaces the file, so a hard link to a note
does not follow its edits. Saving writes the note as the card holds it, with
the same cleaning as reading: carriage returns, control and invisible
characters are dropped.

**A note changed elsewhere is never overwritten.** Notes are files another
editor or a sync tool may write too, so the card replaces a note only while
it still holds what the card last read or wrote there: the MD5 of the exact
bytes the helper read, or of the text the card wrote. While the note has
unsaved words, or is open in any card's editor (each card counts on its own,
so one closing does not end another's), no read is believed at all: not its
text, its version, its size nor its encoding. Once nothing holds it, it is
read again. The save hands the helper that MD5; the helper checks the file,
swaps the new one in atomically (`renameat2` with `RENAME_EXCHANGE`) and
checks what it displaced, and if that is not the version given, swaps it
back. If the note changed at any point, including into something the card
could not edit (not UTF-8, over 64 KB, over 20,000 characters), the words
typed here go to a new note beside it, `<name>-conflict.md`, and the card
opens that copy and says which note changed, so both versions are there to
merge by hand. A note the card holds no version of is treated the same way.
Where the exchange is not supported (some FUSE mounts, exfat), nothing is
replaced by a plain rename. The note is first renamed aside to a hidden
`.displaced.<suffix>.<name>`, which takes whatever is under its name at that
instant, and is checked there; only then is the new file put in place, by a
hard link or, without those, a rename with `RENAME_NOREPLACE`, used only on
filesystems whose kernel driver has it (exfat, FAT, ext2/3/4, btrfs, xfs,
tmpfs, f2fs), since elsewhere `mv -n` would check and then rename. A folder
offering none of these (some FUSE mounts) cannot have a note replaced safely,
so the save fails before anything is moved and the words stay in the card,
unsaved. For that instant the note's name is empty, which a sync tool watching
the folder may notice and then see filled again. If the note changed, or
anything appeared under its name meanwhile (another editor saving, a script
appending), the version moved aside goes back under its name, or is kept
beside it as `<name>-recovered-*.md` unless it is byte for byte what is there
now; the words typed here go to the conflict copy as above. A trap does the
same if the helper is stopped by a signal in between; killed outright, it
leaves the note hidden, and the first listing of the folder once a minute has
passed puts it back the same way, at most twenty at a time, and never while
a save holds the folder's lock (FAT keeps a file's age across a rename, so
age alone could not tell). A note deleted elsewhere while it is edited
is written again, never over a file that appeared under its name meanwhile.
Should putting a version back fail after an exchange, it goes back under its
name if that is free, else beside the note as `<name>-recovered-*.md`, else
to the hidden copy above, when the filesystem allows even that rename. What
neither path can see is a program that opened the note before the check and
writes into that same file after it, in place: those bytes are lost with the
old version. Writers that replace the file, or write before the check, are
covered. A note whose bytes are not UTF-8 (checked by
decoding them strictly, and again by the card) is shown and never written,
since saving it would change them.

**A note is read with a bound.** The card never loads a note whole to find
out it is too big: the helper reads at most 64 KB of it, from a plain file
and not a link, under a two-second timeout. It checks that the file it opened
is the one it checked (by device and inode, on the open descriptor) and that
the name still holds it afterwards; a larger note is not loaded at all. The
copy it reads into is made in `$XDG_RUNTIME_DIR`, which a desktop session
always has, so reading does not write into the notes folder. A file watcher only says when to read again; it never reads.

**A card's options are written by the bar widget, not by the card.** Calendar,
Clock, Weather, Photos and Shortcuts can show their options on the card itself.
The desktop never writes settings: a card asks the bar widget, the plugin's
only writer, which accepts only the keys those cards own — never `cards`, the
position or the update check — and normalises the value like any other.
`tests/options.test.js` asserts the allowlist against prototype names. Device names are rendered as
`Text.PlainText` and never interpreted.

**It ships eight helper scripts, and what each one accepts is bounded.**
`scripts/omawidgets-probe` runs once per session to find where your sensors
live: it accepts no input, pins `PATH`, resolves every path it reports and
refuses any that does not land inside `/sys` or `/proc` — which the plugin
checks again before opening one. `scripts/omawidgets-probe-gpu` is the GPU half
of it, sourced rather than run. `scripts/omawidgets-fetch` takes a source, a destination, a byte cap and a
mode, and validates all four, as described above. `scripts/omawidgets-calendar` takes
one to four absolute folders, refuses `..` and newlines, and reads `.ics` files
under a count, size, depth and time ceiling. `scripts/omawidgets-zones` takes
up to eight time zone names, looks each up only if it is shaped like an IANA
name and is a file under `/usr/share/zoneinfo`, passes it to `date` only as
`TZ=`, and never echoes it back; with `--here` alone it instead prints the
system's own zone and its coordinates from `zone1970.tab`, both checked for
shape, under a two-second timeout. `scripts/omawidgets-photos` takes one absolute
folder, refuses `..` and newlines, follows no symlink below it while listing,
and lists at most 2000 pictures three levels deep, skipping any name with a
control character; each picture shown is then copied by `omawidgets-fetch
local-image`, which allows local files up to 16 MB and keeps remote ones at
1 MB. That copy does follow a symlink swapped in after the listing, but only a
picture can come out of it. `scripts/omawidgets-notes` takes one absolute folder, refuses `..` and
newlines, lists at most a hundred regular `.md` files directly in it with
plain names (read NUL-separated, so a name holding a newline cannot forge a
line), checks each again to be a plain file and not a link, and reads only the
first 2 KB of each, under a one-second timeout, for a first line it cuts to 200
bytes. It is also the notes card's only way to write: `--save` takes at most
64 KB on stdin, writes a new file in the folder and puts it under the note's
name without following a link, refuses a name that is a link or not a plain
file, and creates a new note only where nothing is (a hard link, or a
`RENAME_NOREPLACE` rename). It replaces a note only when the file's MD5,
computed under a two-second timeout, still matches the one the card gives it,
before and after the swap or the move aside described above. The listing
writes in two cases only, both skipped while a save holds a lock on the
folder: it deletes the helper's own temporary files once ten minutes old, and
puts back notes a killed save left hidden, the same way (dropping one that is
byte for byte what is there). `--read` gives the card a note's MD5, whether it is UTF-8,
and at most 64 KB of it. The calendar and
photo helpers check their folders under a timeout, so a network mount that stopped answering cannot hang them. `scripts/omawidgets-dev-sync` is a
development convenience that copies a checkout into the plugin directory;
nothing runs it during `omarchy plugin add`, `enable`, `update` or `remove`.
