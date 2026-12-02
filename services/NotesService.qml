import QtQuick
import Quickshell
import Quickshell.Io
import "../model/Notes.js" as Notes

// The notes card's notes: one Markdown file each, in
// $XDG_STATE_HOME/omawidgets/notes/, next to the to-do list and never in
// shell.json. One note is open at a time; typing is saved a moment after it
// stops, not on every key, and a new note is only written once it has words.
Item {
  id: root

  // The card is on screen: look now and then for notes added from outside.
  property bool active: false

  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME")
    || (Quickshell.env("HOME") + "/.local/state")
  readonly property string stateDir: stateHome + "/omawidgets"
  readonly property string notesDir: stateDir + "/notes"
  // Where the single note lived before 1.11; moved into the folder once.
  readonly property string legacyPath: stateDir + "/notes.txt"
  // Only an absolute folder is ever handed to a command, so no part of it can
  // be read as an option.
  readonly property bool usable: notesDir.charAt(0) === "/"

  // { name, modified, title } for each note, most recently changed first.
  property var entries: []
  readonly property var names: entries.map(function (e) { return e.name })
  property string current: ""
  readonly property int index: names.indexOf(current)
  readonly property string currentPath: current === "" ? "" : notesDir + "/" + current
  // A note made here and not written yet: it has no file until it has words.
  property bool fresh: false
  property string text: ""
  property bool loaded: false
  readonly property bool oversized: current !== "" && noteFile.oversized
  property bool migrated: false

  // The folder, as the user would write it, for the card's tooltip.
  readonly property string shownDir: {
    var home = Quickshell.env("HOME") || ""
    return home !== "" && notesDir.indexOf(home + "/") === 0 ? "~" + notesDir.substring(home.length) : notesDir
  }

  function setText(next) {
    var body = Notes.clean(next)
    if (body === text) return
    text = body
    saveLater.restart()
  }

  // One more line on the note shown, or on a new one when there is none.
  function append(line) {
    if (current === "") newNote("")
    setText(Notes.append(text, line))
    saveNow()
  }

  function saveNow() {
    saveLater.stop()
    // Refusing to write over a file that could not be read keeps a note nobody
    // could see from being replaced by an empty one.
    if (!loaded || oversized || current === "" || (fresh && text === "")) return
    writer.setText(text)
    fresh = false
    // The list shows each note's first line and when it changed.
    relist()
  }

  function show(name) {
    saveNow()
    // A new note left without a word is not kept.
    if (fresh && text === "" && name !== current) {
      var gone = current
      entries = entries.filter(function (e) { return e.name !== gone })
    }
    if (name === current) {
      if (name === "") loaded = true
      return
    }
    loaded = name === ""
    text = ""
    fresh = false
    current = name
  }

  function newNote(body) {
    // Through show, so an untouched new note before this one is let go.
    show("")
    var name = Notes.newName(new Date(), names)
    entries = [{ name: name, modified: Date.now(), title: "" }].concat(entries).slice(0, Notes.MAX_NOTES)
    current = name
    text = Notes.clean(body || "")
    fresh = true
    loaded = true
    if (text !== "") saveNow()
  }

  // Back to the list: a new note left without a word is not kept, anything
  // else stays the one `appendNote` adds to.
  function release() {
    if (fresh && text === "") show("")
    else saveNow()
  }

  // To the desktop's Trash rather than gone, so a slip can be undone.
  function removeCurrent() {
    if (current === "" || !usable) return
    saveLater.stop()
    var at = index, path = currentPath, written = !fresh
    var gone = current
    entries = entries.filter(function (e) { return e.name !== gone })
    var rest = names
    fresh = false
    loaded = false
    current = ""
    if (written) {
      trasher.command = ["gio", "trash", "--", path]
      trasher.running = true
    }
    show(rest.length > 0 ? rest[Math.min(at, rest.length - 1)] : "")
  }

  function relist() { if (usable && !lister.running) lister.running = true }

  function openFolder() { if (usable) Quickshell.execDetached(["xdg-open", notesDir]) }

  onActiveChanged: if (active) relist()

  Timer { id: saveLater; interval: 800; onTriggered: root.saveNow() }
  Timer { interval: 30000; repeat: true; running: root.active; onTriggered: root.relist() }

  FileView {
    id: writer
    path: root.currentPath
    printErrors: false
    atomicWrites: true
    // Written before the path can move on to the next note.
    blockWrites: true
  }

  Process {
    id: mkdirProcess
    // 0700, and tightened if they already exist: notes and to-dos are nobody
    // else's business. install -d sets the mode on an existing folder too.
    command: ["install", "-d", "-m", "700", "--", root.stateDir, root.notesDir]
    onExited: root.relist()
  }

  // The folder's notes with their first lines, from a bounded helper: regular
  // files only, one level, under timeouts and a count.
  Process {
    id: lister
    command: ["bash", "--", decodeURIComponent(String(Qt.resolvedUrl("../scripts/omawidgets-notes")).substring(7)),
      root.notesDir]
    stdout: StdioCollector {
      onStreamFinished: {
        var found = Notes.parseListing(text)
        // The single note of older versions becomes the first note here.
        if (found.length === 0 && !root.migrated) {
          root.migrated = true
          migrator.running = true
          return
        }
        var names = found.map(function (e) { return e.name })
        if (root.fresh && names.indexOf(root.current) === -1)
          found = [{ name: root.current, modified: Date.now(), title: "" }].concat(found)
        root.entries = found
        if (root.names.indexOf(root.current) === -1) root.show(found.length > 0 ? found[0].name : "")
      }
    }
  }

  Process {
    id: migrator
    command: ["mv", "-n", "--", root.legacyPath, root.notesDir + "/notes.md"]
    onExited: root.relist()
  }

  Process { id: trasher; onExited: root.relist() }

  GuardedFile {
    id: noteFile
    path: root.currentPath
    maxBytes: Notes.MAX_FILE
    // Edits made here are newer than the file until they are saved, so a read
    // that lands mid-typing does not take the words back.
    onTextLoaded: function (body) {
      if (root.current === "") return
      if (!saveLater.running) root.text = Notes.clean(body)
      root.loaded = true
    }
    onMissing: root.loaded = true
  }

  Component.onCompleted: if (usable) mkdirProcess.running = true
  Component.onDestruction: if (saveLater.running) saveNow()
}
