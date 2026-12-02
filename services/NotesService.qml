import QtQuick
import Quickshell
import "../model/Notes.js" as Notes

// The notes card's notes: one Markdown file each, in
// $XDG_STATE_HOME/omawidgets/notes/, next to the to-do list and never in
// shell.json. One note is open at a time; typing is saved a moment after it
// stops, not on every key, and a new note is only written once it has words.
// Only what was typed is ever written: opening a note and leaving it again
// leaves its file exactly as it was.
Item {
  id: root

  // The card is on screen: look now and then for notes added from outside.
  property bool active: false

  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME")
    || (Quickshell.env("HOME") + "/.local/state")
  readonly property string stateDir: stateHome + "/omawidgets"
  readonly property string notesDir: stateDir + "/notes"
  readonly property string legacyPath: stateDir + "/notes.txt"
  readonly property bool usable: folder.usable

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
  // Typed and not yet saved. Nothing else is ever written.
  property bool dirty: false
  // A note longer than the card edits is shown and never written over, like
  // one too large to read: saving it would cut it short.
  property bool tooLong: false
  readonly property bool oversized: current !== "" && (noteFile.oversized || tooLong)
  // The card has the note open for typing; `appendNote` waits for it.
  property bool editing: false
  // Bumped by every save that lands (see NotesFolder.generation).
  property int writes: 0

  // The folder, as the user would write it, for the card's tooltip.
  readonly property string shownDir: {
    var home = Quickshell.env("HOME") || ""
    return home !== "" && notesDir.indexOf(home + "/") === 0 ? "~" + notesDir.substring(home.length) : notesDir
  }

  // What the editor typed into `forName`: dropped if another note has been
  // opened since, so words can only ever land in the note they were typed in.
  function setText(next, forName) {
    if (forName !== undefined && forName !== current) return
    var body = Notes.clean(next)
    if (body === text) return
    text = body
    dirty = true
    saveLater.restart()
  }

  // One more line on the note shown, or on a new one when there is none.
  function append(line) {
    if (current === "") newNote("")
    if (!loaded || oversized || editing) return false
    setText(Notes.append(text, line))
    saveNow()
    return true
  }

  function saveNow() {
    saveLater.stop()
    // Refusing to write over a file that could not be read keeps a note nobody
    // could see from being replaced by an empty one.
    if (!dirty || !loaded || oversized || current === "" || (fresh && text === "")) return
    saver.save(current, text, fresh)
    fresh = false
    dirty = false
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
    dirty = false
    tooLong = false
    current = name
  }

  function newNote(body) {
    // Through show, so an untouched new note before this one is let go.
    show("")
    var name = Notes.newName(new Date(), names.concat(saver.queue.map(function (j) { return j.name })))
    entries = [{ name: name, modified: Date.now(), title: "" }].concat(entries).slice(0, Notes.MAX_NOTES)
    current = name
    text = Notes.clean(body || "")
    fresh = true
    loaded = true
    dirty = text !== ""
    saveNow()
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
    var at = index, path = currentPath, written = !fresh || saver.writing(current)
    var gone = current
    saver.drop(gone)
    entries = entries.filter(function (e) { return e.name !== gone })
    var rest = names
    fresh = false
    loaded = false
    current = ""
    // After a save of it still being written, or that save would bring it back.
    if (written && saver.writing(gone)) trashAfter = path
    else if (written) folder.trash(path)
    show(rest.length > 0 ? rest[Math.min(at, rest.length - 1)] : "")
  }

  property string trashAfter: ""

  function relist() { folder.relist() }
  function openFolder() { folder.open() }

  onActiveChanged: if (active) relist()

  Timer { id: saveLater; interval: 800; onTriggered: root.saveNow() }
  Timer { interval: 30000; repeat: true; running: root.active; onTriggered: root.relist() }

  NoteSaver {
    id: saver
    folder: root.notesDir
    onSaved: function (name) {
      root.writes++
      if (root.trashAfter === root.notesDir + "/" + name) { folder.trash(root.trashAfter); root.trashAfter = "" }
      // The list shows each note's first line and when it changed.
      root.relist()
    }
    // Another file already has the new note's name: it takes the next one.
    onTaken: function (name, text) {
      var next = Notes.newName(new Date(), root.names.concat([name]))
      root.entries = root.entries.map(function (e) { return e.name === name ? { name: next, modified: e.modified, title: e.title } : e })
      if (root.current === name) root.current = next
      save(next, text, true)
    }
  }

  NotesFolder {
    id: folder
    stateDir: root.stateDir
    folder: root.notesDir
    legacyPath: root.legacyPath
    generation: root.writes
    holding: saver.busy
    onListed: function (found) {
      var names = found.map(function (e) { return e.name })
      if (root.fresh && names.indexOf(root.current) === -1)
        found = [{ name: root.current, modified: Date.now(), title: "" }].concat(found)
      root.entries = found
      if (root.names.indexOf(root.current) === -1) root.show(found.length > 0 ? found[0].name : "")
    }
  }

  GuardedFile {
    id: noteFile
    path: root.currentPath
    maxBytes: Notes.MAX_FILE
    // Edits made here are newer than the file until they are saved, so a read
    // that lands mid-typing does not take the words back.
    onTextLoaded: function (body) {
      if (root.current === "") return
      root.tooLong = body.length > Notes.MAX_CHARS
      if (!root.dirty) root.text = Notes.clean(body)
      root.loaded = true
    }
    onMissing: root.loaded = true
  }

  Component.onDestruction: if (saveLater.running) saveNow()
}
