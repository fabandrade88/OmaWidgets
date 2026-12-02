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
  // A new note's name was taken on disk; nothing was written.
  signal taken(string name, string text)
  signal failed(string name, int code)

  function save(name, text, isNew) {
    var next = queue.slice()
    for (var i = 0; i < next.length; i++) {
      if (next[i].name === name) {
        next[i] = { name: name, text: text, isNew: next[i].isNew }
        queue = next
        return
      }
    }
    next.push({ name: name, text: text, isNew: isNew })
    queue = next
    pump()
  }

  // A note sent to the Trash: whatever was waiting for it is not written.
  function drop(name) {
    queue = queue.filter(function (job) { return job.name !== name })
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
      if (code === 0) root.saved(job.name)
      else if (code === 3) root.taken(job.name, job.text)
      else root.failed(job.name, code)
      Qt.callLater(root.pump)
    }
  }
}
