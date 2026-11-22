import QtQuick
import Quickshell
import Quickshell.Io
import "../model/Photos.js" as Photos

// The photo frame's pictures, one at a time.
//
// The folder is listed by scripts/omawidgets-photos when the card comes on and
// every thirty minutes. Each picture is then copied by omawidgets-fetch
// local-image — a regular file, read under a timeout, gated on its magic bytes
// and its declared size in pixels — and the Image only ever points at that
// copy, in this user's runtime directory. A picture the helper refuses is
// skipped for the next, up to five in a row.
Item {
  id: root

  property var config: ({})
  property bool active: false

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string folder: Photos.expand(config.photosPath, home)
  readonly property int minutes: config.photosMinutes || 5
  readonly property string scriptPath: localPath(Qt.resolvedUrl("../scripts/omawidgets-photos"))

  property var photos: []
  property var order: []
  property int position: -1
  property string current: ""
  property string shownPath: ""
  property int misses: 0
  property bool listed: false

  readonly property int count: photos.length

  function localPath(url) {
    var text = String(url || "")
    return text.indexOf("file://") === 0 ? decodeURIComponent(text.substring(7)) : ""
  }

  function refresh() {
    if (!active || folder === "" || scriptPath === "" || lister.running) return
    lister.command = ["bash", "--", scriptPath, folder]
    lister.running = true
  }

  function next() {
    if (photos.length === 0) return
    position = position + 1
    if (position >= order.length) {
      order = Photos.shuffle(photos.length)
      position = 0
    }
    current = photos[order[position]] || ""
    if (current !== "") fetcher.get(current)
    rotation.restart()
  }

  onFolderChanged: {
    photos = []
    order = []
    position = -1
    current = ""
    shownPath = ""
    listed = false
    refresh()
  }
  onActiveChanged: if (active) refresh()

  Process {
    id: lister
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var list = Photos.parseList(text, root.folder)
        var changed = list.join("\n") !== root.photos.join("\n")
        root.listed = true
        if (!changed) return
        root.photos = list
        root.order = []
        root.position = -1
        if (list.length === 0) { root.current = ""; root.shownPath = ""; return }
        root.misses = 0
        root.next()
      }
    }
  }

  Fetcher {
    id: fetcher
    name: "photo"
    kind: "local-image"
    maxBytes: Photos.MAX_BYTES
    onFetched: function (path) {
      root.misses = 0
      root.shownPath = "file://" + path
    }
    onFailed: function (code) {
      root.misses = root.misses + 1
      if (root.misses < 5) root.next()
    }
  }

  Timer {
    id: rotation
    interval: root.minutes * 60000
    repeat: true
    running: root.active && root.photos.length > 1
    onTriggered: root.next()
  }

  Timer {
    interval: 30 * 60000
    repeat: true
    running: root.active
    onTriggered: root.refresh()
  }
}
