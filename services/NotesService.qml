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

  property var names: []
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
  }

  function show(name) {
    saveNow()
    // A new note left without a word is not kept.
    if (fresh && text === "" && name !== current) {
      var gone = current
      names = names.filter(function (n) { return n !== gone })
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

  // Older and newer notes, round and round.
  function step(delta) {
    if (names.length < 2) return
    show(names[(Math.max(0, index) + delta + names.length) % names.length])
  }

  function newNote(body) {
    saveNow()
    var name = Notes.newName(new Date(), names)
    names = [name].concat(names).slice(0, Notes.MAX_NOTES)
    current = name
    text = Notes.clean(body || "")
    fresh = true
    loaded = true
    if (text !== "") saveNow()
  }

  // To the desktop's Trash rather than gone, so a slip can be undone.
  function removeCurrent() {
    if (current === "" || !usable) return
    saveLater.stop()
    var at = index, path = currentPath, written = !fresh
    var rest = names.filter(function (n) { return n !== root.current })
    names = rest
    fresh = false
    loaded = false
    current = ""
    if (written) {
      trasher.command = ["gio", "trash", "--", path]
      trasher.running = true
    }
    show(rest.length > 0 ? rest[Math.min(at, rest.length - 1)] : "")
  }

  function relist() {
    if (usable && !lister.running) lister.running = true
  }

  function openFolder() {
    if (usable) Quickshell.execDetached(["xdg-open", notesDir])
  }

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

  // The folder's .md files, by name only: regular files (find does not follow
  // links), one level, under a timeout and a count.
  Process {
    id: lister
    command: ["bash", "-c", "timeout 3 find \"$1\" -maxdepth 1 -type f -name '*.md' -printf '%f\\n' | head -n 1000",
      "omawidgets-notes", root.notesDir]
    stdout: StdioCollector {
      onStreamFinished: {
        var found = Notes.parseListing(text)
        // The single note of older versions becomes the first note here.
        if (found.length === 0 && !root.migrated) {
          root.migrated = true
          migrator.running = true
          return
        }
        if (root.fresh && found.indexOf(root.current) === -1) found = [root.current].concat(found)
        root.names = found
        if (found.indexOf(root.current) === -1) root.show(found.length > 0 ? found[0] : "")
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
