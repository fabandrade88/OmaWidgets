import QtQuick
import Quickshell
import Quickshell.Io
import "../model/Notes.js" as Notes

// The notes card's text, and the file it lives in:
// $XDG_STATE_HOME/omawidgets/notes.txt, next to the to-do list and never in
// shell.json. Typing is saved a moment after it stops, not on every key.
Item {
  id: root

  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME")
    || (Quickshell.env("HOME") + "/.local/state")
  readonly property string stateDir: stateHome + "/omawidgets"
  readonly property string statePath: stateDir + "/notes.txt"

  property string text: ""
  property bool loaded: false
  readonly property bool oversized: stateFile.oversized

  // What the card or IPC wants the note to say. Saved after a pause, so a
  // burst of typing is one write.
  function setText(next) {
    var body = Notes.clean(next)
    if (body === text) return
    text = body
    saveLater.restart()
  }

  // The folder, as the user would write it, for the card's tooltip.
  readonly property string shownDir: {
    var home = Quickshell.env("HOME") || ""
    return home !== "" && stateDir.indexOf(home + "/") === 0 ? "~" + stateDir.substring(home.length) : stateDir
  }

  // Opens the folder in the file manager, so the note can be copied, backed up
  // or opened in an editor. An argument, never a command line, and only an
  // absolute path, so it cannot be read as one of xdg-open's options.
  function openFolder() {
    if (stateDir.charAt(0) !== "/") return
    Quickshell.execDetached(["xdg-open", stateDir])
  }

  function append(line) {
    setText(Notes.append(text, line))
    saveNow()
  }

  function saveNow() {
    saveLater.stop()
    // Refusing to write over a file that could not be read keeps a note nobody
    // could see from being replaced by an empty one.
    if (!loaded || oversized) return
    writer.setText(text)
  }

  Timer {
    id: saveLater
    interval: 800
    onTriggered: root.saveNow()
  }

  FileView {
    id: writer
    path: root.statePath
    printErrors: false
    atomicWrites: true
  }

  Process {
    id: mkdirProcess
    // 0700, and tightened if it already exists: notes and to-dos are nobody
    // else's business. install -d sets the mode on an existing folder too.
    command: ["install", "-d", "-m", "700", "--", root.stateDir]
    onExited: stateFile.reload()
  }

  GuardedFile {
    id: stateFile
    path: root.statePath
    maxBytes: Notes.MAX_FILE
    // Edits made here are newer than the file until they are saved, so a read
    // that lands mid-typing does not take the words back.
    onTextLoaded: function (body) {
      if (!saveLater.running) root.text = Notes.clean(body)
      root.loaded = true
    }
    onMissing: root.loaded = true
  }

  Component.onCompleted: mkdirProcess.running = true
  Component.onDestruction: if (saveLater.running) saveNow()
}
