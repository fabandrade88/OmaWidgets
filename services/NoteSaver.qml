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
//
// A note is replaced only while its file still holds what was last read or
// written here (`bases`, an MD5 per note): one changed elsewhere meanwhile is
// left alone, and `conflicted` hands its words back to be kept apart.
Item {
  id: root

  property string folder: ""
  readonly property string scriptPath:
    decodeURIComponent(String(Qt.resolvedUrl("../scripts/omawidgets-notes")).substring(7))
  readonly property bool busy: process.running || queue.length > 0

  property var queue: []
  // Notes whose last save failed, by name: { text, isNew }. Their words stay
  // here, shown when the note is opened, until a save of them lands.
  property var unsaved: ({})
  // What each note's file held when last read or written here, as an MD5.
  property var bases: ({})

  signal saved(string name)
  // A new note's name was taken on disk; nothing was written. `tried` holds
  // every name tried for it, so the owner picks another and knows when to stop.
  signal taken(string name, string text, var tried)
  signal failed(string name, int code, bool isNew)
  // The save of a note deleted meanwhile has ended; `wrote` if a file is
  // there to send to the Trash.
  signal cancelled(string name, bool wrote)
  // The note's file changed elsewhere since it was read; nothing was written.
  signal conflicted(string name, string text)

  // Records the file a note holds (its text as read or written), or forgets it.
  function know(name, text) {
    var next = Object.assign({}, bases)
    if (text === null) delete next[name]
    else next[name] = Qt.md5(text)
    bases = next
  }

  function save(name, text, isNew, tried) {
    keep(name, null)
    var next = queue.slice()
    for (var i = 0; i < next.length; i++) {
      if (next[i].name === name) {
        next[i] = { name: name, text: text, isNew: next[i].isNew, tried: next[i].tried }
        queue = next
        return
      }
    }
    next.push({ name: name, text: text, isNew: isNew, tried: tried || [] })
    queue = next
    pump()
  }

  // Records (or, with null, forgets) words that could not be written.
  function keep(name, entry) {
    if (!entry && !unsaved[name]) return
    var next = Object.assign({}, unsaved)
    if (entry) next[name] = entry
    else delete next[name]
    unsaved = next
  }

  // Gives up on a note's save: its words are kept, and the owner told.
  function fail(name, text, isNew, code) {
    keep(name, { text: text, isNew: isNew })
    root.failed(name, code, isNew)
  }

  // Takes a note's queued save out of the queue, if it has one.
  function take(name) {
    var found = null
    queue = queue.filter(function (job) {
      if (job.name !== name) return true
      found = job
      return false
    })
    return found
  }

  // A note sent to the Trash: nothing more of it is written, and one being
  // written is marked so its file is trashed when it lands. Says what is left
  // to do: "later" (on landing), "trash" (a file exists) or "nothing".
  function cancel(name, onDisk) {
    var queued = take(name), kept = unsaved[name]
    keep(name, null)
    if (writing(name)) { process.job.cancelled = true; return "later" }
    var isNew = queued ? queued.isNew : kept ? kept.isNew : !onDisk
    return isNew ? "nothing" : "trash"
  }

  // The newest text waiting to be written for a note, or null: what the note
  // says until that save lands, rather than the file it is replacing.
  function pending(name) {
    for (var i = queue.length - 1; i >= 0; i--) if (queue[i].name === name) return queue[i].text
    return writing(name) ? process.job.text : null
  }

  // Every name a save holds: queued, being written, or kept after failing.
  function names() {
    return queue.map(function (j) { return j.name })
      .concat(process.job ? [process.job.name] : [], Object.keys(unsaved))
  }

  function writing(name) {
    return process.running && process.job && process.job.name === name
  }

  function pump() {
    if (process.running || queue.length === 0 || folder.charAt(0) !== "/") return
    var job = queue[0]
    queue = queue.slice(1)
    process.job = job
    process.command = ["bash", "--", scriptPath, "--save", folder, job.name]
      .concat(job.isNew ? ["new"] : ["replace", bases[job.name] || "none"])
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
      if (job.cancelled) root.cancelled(job.name, code === 0 || !job.isNew)
      else if (code === 0) { root.keep(job.name, null); root.know(job.name, job.text); root.saved(job.name) }
      else {
        // Newer words for the same note, queued meanwhile, go with this outcome.
        var later = root.take(job.name)
        var text = later ? later.text : job.text
        if (code === 3) root.taken(job.name, text, job.tried.concat([job.name]))
        else if (code === 7) { root.know(job.name, null); root.conflicted(job.name, text) }
        else root.fail(job.name, text, job.isNew, code)
      }
      Qt.callLater(root.pump)
    }
  }
}
