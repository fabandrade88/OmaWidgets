import QtQuick
import Quickshell.Io

// Reads one note through `omawidgets-notes --read`, and again whenever it changes.
//
// Not a GuardedFile: a FileView loads the whole file before its size can be
// known, and a note is a file anything may write. The helper reads 64 KB at
// most, from a plain file, under a timeout, and gives the MD5 of exactly the
// bytes it read, which is the version a save may replace. A FileView still
// watches the note, but never loads it.
//
// While `hold` is set (the note has unsaved words, or is open in an editor),
// no read is believed: not its text, its version, nor its size or encoding.
// The words typed are measured against the version they began from, and a
// save of them finds any change made since; once the hold ends it reads again.
Item {
  id: root

  property string folder: ""
  property string name: ""
  property bool hold: false
  readonly property bool oversized: _oversized
  readonly property string scriptPath:
    decodeURIComponent(String(Qt.resolvedUrl("../scripts/omawidgets-notes")).substring(7))

  // `raw`: the bytes are not UTF-8, so saving the text would change them.
  signal textLoaded(string body, string sum, bool raw)
  signal missing()

  property bool _oversized: false
  property bool _again: false
  property bool _stale: false // something changed while held

  function read() {
    if (name === "" || folder.charAt(0) !== "/") return
    if (hold) { _stale = true; return }
    if (reader.running) { _again = true; return }
    reader.forName = name
    reader.command = ["bash", "--", scriptPath, "--read", folder, name]
    reader.running = true
  }

  onNameChanged: { _oversized = false; _stale = false; read() }
  onHoldChanged: if (!hold && _stale) { _stale = false; read() }
  onFolderChanged: read()

  FileView {
    path: root.name === "" ? "" : root.folder + "/" + root.name
    preload: false
    blockAllReads: true
    watchChanges: true
    printErrors: false
    onFileChanged: settle.restart()
  }

  // Coalesced: a writer rewriting the note in a loop costs one read per pause.
  Timer { id: settle; interval: 200; onTriggered: root.read() }

  Process {
    id: reader
    property string forName: ""
    property int code: -1
    property int done: 0 // the exit and the end of stdout, in either order
    onStarted: { code = -1; done = 0 }
    stdout: StdioCollector { id: out; onStreamFinished: reader.finish() }
    onExited: function (exitCode) { code = exitCode; finish() }
    function finish() {
      if (++done < 2) return
      // A read of a note no longer shown says nothing about the one that is.
      if (root._again || forName !== root.name) { root._again = false; Qt.callLater(root.read); return }
      if (root.hold) { root._stale = true; return } // began before the hold: not believed
      root._oversized = code === 6
      var text = out.text, cut = text.indexOf("\n"), head = text.substring(0, cut)
      if (code === 0 && (cut === 32 || head === head.substring(0, 32) + " raw"))
        root.textLoaded(text.substring(cut + 1), head.substring(0, 32), cut !== 32)
      else if (code !== 6) root.missing()
    }
  }
}
