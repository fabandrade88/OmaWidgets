import QtQuick
import Quickshell
import "../model/Notes.js" as Notes

// The notes card's notes: one Markdown file each in $XDG_STATE_HOME/omawidgets/
// notes/. One is open at a time; typing is saved a moment after it stops, a new
// note once it has words, and only what was typed is ever written.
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
    // Never over a file that could not be read, or it is replaced unseen.
    if (!dirty || !loaded || oversized || current === "" || (fresh && text === "")) return
    saver.save(current, text, fresh)
    fresh = false
    dirty = false
  }

  function show(name) {
    saveNow()
    if (fresh && text === "" && name !== current) { // an empty new note is let go
      var gone = current
      entries = entries.filter(function (e) { return e.name !== gone })
    }
    if (name === current) {
      if (name === "") loaded = true
      return
    }
    // A note whose save has not landed, or failed, says what that save says,
    // not what the file it is replacing still does; a failed one is retried.
    var waiting = name === "" ? null : saver.pending(name)
    var kept = name === "" ? null : saver.unsaved[name] || null
    if (waiting === null && kept) waiting = kept.text
    loaded = name === "" || waiting !== null
    holdRead = waiting !== null
    text = waiting !== null ? waiting : ""
    fresh = !!kept && kept.isNew
    dirty = !!kept
    saveFailed = !!kept
    tooLong = false
    current = name
  }
  property bool holdRead: false; property bool saveFailed: false // a save's text shown; kept after failing
  function newNote(body) {
    // Through show, so an untouched new note before this one is let go.
    show("")
    var name = Notes.newName(new Date(), names.concat(saver.names(), Object.keys(folder.leaving)))
    entries = [{ name: name, modified: Date.now(), title: "" }].concat(entries).slice(0, Notes.MAX_NOTES)
    current = name
    text = Notes.clean(body || "")
    fresh = true
    loaded = true
    holdRead = true // a file already under its name is not this note's
    dirty = text !== ""
    saveNow()
  }

  // Back to the list: an empty new note is let go; else `appendNote` adds here.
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
    var left = saver.cancel(gone, !fresh)
    if (left === "trash") folder.trash(path)
    else if (left === "later") folder.hide(gone, true)
    else relist()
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
      // The text shown stays the newest save's while another is still waiting.
      if (name === root.current) { root.saveFailed = false; root.fresh = false; root.holdRead = saver.pending(name) !== null }
      root.relist() // the list shows each note's first line and when it changed
    }
    onFailed: function (name, code, isNew) {
      if (name !== root.current) return
      root.holdRead = false
      root.saveFailed = true
      root.dirty = true
      root.fresh = isNew
    }
    onCancelled: function (name, wrote) { wrote ? folder.trash(root.notesDir + "/" + name) : folder.hide(name, false) }
    // Another file already has the new note's name: it takes one not tried
    // yet, ten at most, and never reads the file that had the name.
    onTaken: function (name, text, tried) {
      if (tried.length >= 10) { fail(name, text, true, 3); return }
      var next = Notes.newName(new Date(), root.names.concat(tried, saver.names(), Object.keys(folder.leaving)))
      root.entries = root.entries.map(function (e) { return e.name === name ? { name: next, modified: e.modified, title: e.title } : e })
      if (root.current === name) { root.holdRead = true; root.current = next }
      save(next, text, true, tried)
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
      // New notes with no file yet stay listed: the one open, and any kept.
      var have = found.map(function (e) { return e.name })
      var extra = Object.keys(saver.unsaved).filter(function (n) { return saver.unsaved[n].isNew })
      if (root.fresh) extra.push(root.current)
      extra.forEach(function (n) {
        if (have.indexOf(n) === -1) { have.push(n); found = [{ name: n, modified: Date.now(), title: "" }].concat(found) }
      })
      root.entries = found
      if (root.names.indexOf(root.current) === -1) root.show(found.length > 0 ? found[0].name : "")
    }
  }

  GuardedFile {
    id: noteFile
    path: root.currentPath
    maxBytes: Notes.MAX_FILE
    // Words typed here are newer than the file until saved: a read cannot undo them.
    onTextLoaded: function (body) {
      if (root.current === "" || root.holdRead || saver.pending(root.current) !== null) return
      root.tooLong = body.length > Notes.MAX_CHARS
      if (!root.dirty) root.text = Notes.clean(body)
      root.loaded = true
    }
    // Only a new note starts empty; one that cannot be read is not shown blank.
    onMissing: if (root.fresh || root.holdRead) root.loaded = true
  }

  Component.onDestruction: if (saveLater.running) saveNow()
}
