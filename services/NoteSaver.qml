import QtQuick
import Quickshell.Io

// Writes notes through `omawidgets-notes --save`, one at a time, in order.
//
// Not a FileView: its writes follow a symlink to wherever it points, and a
// note's name is only a name in a folder other programs can write to. The
// helper writes a new file and renames it into place, which never follows a
// link, and refuses a name that is one; a new note is created so that it can
// never replace a file already there.
//
// Saves wait in a queue, one entry per note, so saving one note while another
// is still being written loses neither, and a burst of saves to the same note
// writes only its latest text.
Item {
  id: root

  property string folder: ""
  readonly property string scriptPath:
    decodeURIComponent(String(Qt.resolvedUrl("../scripts/omawidgets-notes")).substring(7))
  readonly property bool busy: process.running || queue.length > 0

  property var queue: []

  signal saved(string name)
  // A new note's name was taken on disk; nothing was written. `tries` counts
  // the names tried for this note, so the owner can stop.
  signal taken(string name, string text, int tries)
  signal failed(string name, int code, bool isNew)
  // A note deleted while its save was being written, and the save left a file
  // (or the note had one already): it is the owner's to send to the Trash.
  signal cancelledWrote(string name)

  function save(name, text, isNew, tries) {
    var next = queue.slice()
    for (var i = 0; i < next.length; i++) {
      if (next[i].name === name) {
        next[i] = { name: name, text: text, isNew: next[i].isNew, tries: next[i].tries }
        queue = next
        return
      }
    }
    next.push({ name: name, text: text, isNew: isNew, tries: tries || 0 })
    queue = next
    pump()
  }

  // A note sent to the Trash: whatever was waiting for it is not written,
  // and one being written is marked so its file is trashed when it lands.
  // Says what is left to do: "later" (on landing), "trash" (a file exists),
  // or "nothing" (the note was never written).
  function cancel(name, onDisk) {
    var queuedNew = null
    queue = queue.filter(function (job) {
      if (job.name !== name) return true
      queuedNew = job.isNew
      return false
    })
    if (writing(name)) { process.job.cancelled = true; return "later" }
    if (queuedNew !== null) return queuedNew ? "nothing" : "trash"
    return onDisk ? "trash" : "nothing"
  }

  // The newest text waiting to be written for a note, or null: what the note
  // says until that save lands, rather than the file it is replacing.
  function pending(name) {
    for (var i = queue.length - 1; i >= 0; i--) if (queue[i].name === name) return queue[i].text
    return writing(name) ? process.job.text : null
  }

  function writing(name) {
    return process.running && process.job && process.job.name === name
  }

  function pump() {
    if (process.running || queue.length === 0 || folder.charAt(0) !== "/") return
    var job = queue[0]
    queue = queue.slice(1)
    process.job = job
    process.command = ["bash", "--", scriptPath, "--save", folder, job.name, job.isNew ? "new" : "replace"]
    process.stdinEnabled = true
    process.running = true
  }

  Process {
    id: process
    property var job: null
    onStarted: {
      write(job.text)
      // Closing stdin is the end of the note.
      stdinEnabled = false
    }
    onExited: function (code) {
      var job = process.job
      process.job = null
      if (job.cancelled) {
        if (code === 0 || !job.isNew) root.cancelledWrote(job.name)
      } else if (code === 0) root.saved(job.name)
      else if (code === 3) root.taken(job.name, job.text, job.tries + 1)
      else root.failed(job.name, code, job.isNew)
      Qt.callLater(root.pump)
    }
  }
}
