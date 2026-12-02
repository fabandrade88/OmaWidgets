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

  property bool active: false // the card is on screen: look for notes added outside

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
  property bool fresh: false // made here, no file until it has words
  property string text: ""
  property bool loaded: false
  property bool dirty: false // typed and not yet saved; nothing else is written
  // Longer than the card edits: shown, never written over, which would cut it.
  property bool tooLong: false
  readonly property bool oversized: current !== "" && (noteFile.oversized || tooLong)
  property bool editing: false // the card is typing into it; `appendNote` waits
  property int writes: 0 // bumped by every save that lands (NotesFolder.generation)
  readonly property string shownDir: folder.shownDir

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
    // A note whose save has not landed yet says what that save says, not
    // what the file it is replacing still does.
    var waiting = name === "" ? null : saver.pending(name)
    loaded = name === "" || waiting !== null
    holdRead = waiting !== null
    text = waiting !== null ? waiting : ""
    fresh = false
    dirty = false
    tooLong = false
    current = name
  }
  property bool holdRead: false
  property bool saveFailed: false // kept typed, to try again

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
    var at = index, path = currentPath
    var gone = current
    // A file there now is trashed now; one still being written, when it lands.
    if (saver.cancel(gone, !fresh) === "trash") folder.trash(path)
    entries = entries.filter(function (e) { return e.name !== gone })
    var rest = names
    fresh = false
    loaded = false
    current = ""
    show(rest.length > 0 ? rest[Math.min(at, rest.length - 1)] : "")
  }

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
      if (name === root.current) { root.holdRead = false; root.saveFailed = false }
      // The list shows each note's first line and when it changed.
      root.relist()
    }
    onFailed: function (name, code, isNew) {
      if (name !== root.current) return
      root.holdRead = false
      root.saveFailed = true
      root.dirty = true
      root.fresh = isNew
    }
    onCancelledWrote: function (name) { folder.trash(root.notesDir + "/" + name) }
    // Another file already has the new note's name: it takes the next one,
    // ten times at most.
    onTaken: function (name, text, tries) {
      if (tries >= 10) { failed(name, 3, true); return }
      var next = Notes.newName(new Date(), root.names.concat([name]))
      root.entries = root.entries.map(function (e) { return e.name === name ? { name: next, modified: e.modified, title: e.title } : e })
      if (root.current === name) root.current = next
      save(next, text, true, tries)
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
      if (root.current === "" || root.holdRead) return
      root.tooLong = body.length > Notes.MAX_CHARS
      if (!root.dirty) root.text = Notes.clean(body)
      root.loaded = true
    }
    // Only a note made here may start from nothing: a listed one that cannot
    // be read is not shown as empty, or saving it would replace it.
    onMissing: if (root.fresh || root.holdRead) root.loaded = true
  }

  Component.onDestruction: if (saveLater.running) saveNow()
}
