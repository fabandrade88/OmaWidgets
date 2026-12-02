import QtQuick
import Quickshell
import Quickshell.Io
import "../model/Notes.js" as Notes

// The notes folder itself: made private on start, listed by a bounded helper
// (regular files only, one level, under timeouts and a count), the note of
// older versions moved in once, and notes sent to the Trash. Every path is
// handed over as an argument, and only when it is absolute.
Item {
  id: root

  property string stateDir: ""
  property string folder: ""
  // Where the single note lived before 1.11; moved into the folder once.
  property string legacyPath: ""
  // Bumped by the owner whenever a save lands; a listing taken before that is
  // not believed, because it would not have the note just written.
  property int generation: 0
  // A save is under way, so any listing now could be stale.
  property bool holding: false
  readonly property bool usable: folder.charAt(0) === "/"
  // The folder, as the user would write it, for the card's tooltip.
  readonly property string shownDir: {
    var home = Quickshell.env("HOME") || ""
    return home !== "" && folder.indexOf(home + "/") === 0 ? "~" + folder.substring(home.length) : folder
  }
  property bool migrated: false

  signal listed(var entries)

  function relist() { if (usable && !lister.running) lister.running = true }

  // To the desktop's Trash rather than gone, so a slip can be undone.
  function trash(path) {
    if (path.charAt(0) !== "/") return
    trasher.command = ["gio", "trash", "--", path]
    trasher.running = true
  }

  function open() { if (usable) Quickshell.execDetached(["xdg-open", folder]) }

  Process {
    id: mkdirProcess
    // 0700, and tightened if they already exist: notes and to-dos are nobody
    // else's business. install -d sets the mode on an existing folder too.
    command: ["install", "-d", "-m", "700", "--", root.stateDir, root.folder]
    onExited: root.relist()
  }

  Process {
    id: lister
    command: ["bash", "--", decodeURIComponent(String(Qt.resolvedUrl("../scripts/omawidgets-notes")).substring(7)),
      root.folder]
    property int startedAt: 0
    onStarted: startedAt = root.generation
    stdout: StdioCollector {
      onStreamFinished: {
        if (lister.startedAt !== root.generation || root.holding) { Qt.callLater(root.relist); return }
        var found = Notes.parseListing(text)
        // The single note of older versions becomes the first note here.
        if (found.length === 0 && !root.migrated) {
          root.migrated = true
          migrator.running = true
          return
        }
        root.listed(found)
      }
    }
  }

  Process {
    id: migrator
    command: ["mv", "-n", "--", root.legacyPath, root.folder + "/notes.md"]
    onExited: root.relist()
  }

  Process { id: trasher; onExited: root.relist() }

  Component.onCompleted: if (usable) mkdirProcess.running = true
}
