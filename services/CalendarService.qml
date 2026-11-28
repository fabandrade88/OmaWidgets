import QtQuick
import Quickshell
import Quickshell.Io
import "../model/Calendar.js" as Calendar
import "../model/Ical.js" as Ical

// The calendar card's events: read from .ics files on disk, never from the
// network. Whatever syncs them — vdirsyncer, an export, a mail client — is the
// user's choice and runs outside this plugin.
//
// The files are listed and read by scripts/omawidgets-calendar, which bounds
// the read; this parses what it prints and works out what is coming up. The
// folders come from the `calendarPath` setting, already refused by
// Coerce.path if it is not an absolute or ~/ path, or from a short list of the
// usual places when it is empty.
Item {
  id: root

  property var config: ({})
  property bool active: false

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property var folders: {
    var chosen = String(config.calendarPath || "")
    // "~/" is stored as "~", which is the home folder too.
    if (chosen !== "") return [chosen === "~" || chosen.indexOf("~/") === 0 ? home + chosen.slice(1) : chosen]
    return [home + "/.local/share/calendars", home + "/.calendars",
      home + "/.local/share/khal", home + "/.local/share/evolution/calendar"]
  }
  readonly property string scriptPath: localPath(Qt.resolvedUrl("../scripts/omawidgets-calendar"))

  property var events: []
  property bool loaded: false
  property int clock: 0
  readonly property int days: config.calendarDays || 7
  // Expanding repeat rules is the costly part, and it runs on the shell's own
  // thread, so it happens only when the files or the day change. The minute
  // tick just drops what has ended.
  property real today: Calendar.startOfDay(Date.now())
  property string lastText: ""
  readonly property var expanded: Calendar.agenda(events, today, days, 200)
  readonly property var items: { clock; return Calendar.remaining(expanded, Date.now(), 40) }
  readonly property var next: { clock; return Calendar.upNext(items, Date.now()) }

  // Same rule as HardwareProbe: the script's path comes from this file's own
  // location, never from a setting.
  function localPath(url) {
    var text = String(url || "")
    return text.indexOf("file://") === 0 ? decodeURIComponent(text.substring(7)) : ""
  }

  function refresh() {
    if (reader.running || scriptPath === "" || home === "") return
    reader.command = ["bash", "--", scriptPath].concat(folders)
    reader.running = true
  }

  onFoldersChanged: if (active) refresh()
  onActiveChanged: if (active) refresh()

  Process {
    id: reader
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.loaded = true
        // A sync that changed nothing changes nothing here either.
        if (text === root.lastText) return
        root.lastText = text
        root.events = Ical.parse(text)
        root.loaded = true
        root.clock++
      }
    }
  }

  // The files change when a sync runs, every few minutes at most; the countdown
  // and "now" change every minute.
  Timer {
    interval: 5 * 60000
    repeat: true
    running: root.active
    onTriggered: root.refresh()
  }

  Timer {
    interval: 60000
    repeat: true
    running: root.active
    onTriggered: {
      var day = Calendar.startOfDay(Date.now())
      if (day !== root.today) root.today = day
      root.clock++
    }
  }

  Component.onCompleted: if (active) refresh()
}
