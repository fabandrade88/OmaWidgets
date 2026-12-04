import QtQuick
import Quickshell.Io

// A watched file with a size it refuses to keep re-reading.
//
// Quickshell's FileView has no way to bound a read: by the time the contents can
// be measured they have already been loaded, and a twenty-megabyte file inflates
// the shell's heap by an order of magnitude that it does not give back. The
// parsers cap what they will accept, but that is after the cost has been paid.
//
// So the size is checked on arrival, and a file that comes back too big stops
// being re-read on every change — it is re-checked on a slow timer instead. The
// first read still costs; a daemon rewriting a huge file twice a second no
// longer costs anything more. A file that shrinks back recovers on its own.
Item {
  id: root

  property string path: ""
  property int maxBytes: 256 * 1024
  // How long to wait before looking again at a file that was too large.
  property int recheckMs: 60000

  readonly property bool oversized: _oversized
  readonly property bool ready: _ready
  // The file began with a UTF-8 byte order mark, which text() leaves out: a
  // caller comparing what it read with the bytes on disk puts it back.
  readonly property bool bom: _bom

  // Binary callers get the bytes that were measured rather than a string: the
  // size check has already run on them, and text() would mangle them anyway.
  property bool binary: false

  signal textLoaded(string body)
  signal bytesLoaded(var bytes)
  signal missing()

  property bool _oversized: false
  property bool _ready: false
  property bool _bom: false

  function reload() {
    view.reload()
  }

  // Measured as bytes, before anything asks for it as text. text() converts the
  // whole file to UTF-16 and hands it across a signal as a string, and each of
  // those is a copy; byteLength is a number on a buffer that already exists.
  function _accept() {
    _ready = true
    var bytes = view.data()
    if (!bytes || bytes.byteLength > maxBytes) {
      _oversized = !!bytes
      if (_oversized) recheck.restart()
      return
    }
    _oversized = false
    recheck.stop()
    var head = new Uint8Array(bytes, 0, Math.min(3, bytes.byteLength))
    _bom = head.length === 3 && head[0] === 0xEF && head[1] === 0xBB && head[2] === 0xBF
    if (binary) bytesLoaded(new Uint8Array(bytes))
    else textLoaded(view.text())
  }

  FileView {
    id: view
    path: root.path
    watchChanges: true
    printErrors: false
    // A file already known to be too large is not re-read on every write; the
    // timer below decides when to look again.
    // Coalesced rather than read on every notification. The oversized guard
    // below only suppresses files over the cap; one byte under it, a writer
    // rewriting the file in a loop had this re-reading, re-converting and
    // re-parsing hundreds of kilobytes per write on the UI thread — measured
    // at a few thousand rewrites a second to saturate a core.
    onFileChanged: if (!root._oversized) settle.restart()
    onLoaded: root._accept()
    onLoadFailed: {
      root._ready = true
      root._oversized = false
      root.missing()
    }
  }

  Timer {
    id: settle
    interval: 200
    onTriggered: view.reload()
  }

  Timer {
    id: recheck
    interval: root.recheckMs
    repeat: false
    onTriggered: view.reload()
  }
}
