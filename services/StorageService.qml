import QtQuick
import Quickshell.Io
import "../model/Storage.js" as Storage

// Disks and network for the storage card.
//
// The network is /proc/net/dev, re-read on the sampling interval like the
// performance card's /proc files: no process, no shell. The disks need statvfs,
// which nothing in QML can call, so `df` runs once a minute — local
// filesystems only (-l), so a network mount that stopped answering is never
// asked, and under a five-second timeout regardless. Its argument vector is
// constant: no setting reaches it.
Item {
  id: root

  property bool active: false
  property int intervalMs: 2000
  property int historyLength: 40

  property var disks: []
  property real down: -1
  property real up: -1
  property var downHistory: Storage.remember([], -1, historyLength)
  property var upHistory: Storage.remember([], -1, historyLength)

  property var previous: null
  property real previousAt: 0

  function sample() {
    netFile.reload()
  }

  function refresh() {
    if (!dfProcess.running) dfProcess.running = true
  }

  onActiveChanged: {
    previous = null
    if (active) { refresh(); sample() }
  }

  FileView {
    id: netFile
    path: "/proc/net/dev"
    printErrors: false
    onLoaded: {
      var now = Date.now()
      var next = Storage.parseNetDev(text())
      var r = Storage.rates(root.previous, next, (now - root.previousAt) / 1000)
      root.previous = next
      root.previousAt = now
      root.down = r.down
      root.up = r.up
      root.downHistory = Storage.remember(root.downHistory, r.down, root.historyLength)
      root.upHistory = Storage.remember(root.upHistory, r.up, root.historyLength)
    }
  }

  Process {
    id: dfProcess
    command: ["env", "LC_ALL=C", "timeout", "5", "df", "-B1", "-l",
      "--output=source,fstype,size,used,avail,target"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.disks = Storage.parseDf(text)
    }
  }

  Timer {
    interval: root.intervalMs
    repeat: true
    running: root.active
    onTriggered: root.sample()
  }

  Timer {
    interval: 60000
    repeat: true
    running: root.active
    onTriggered: root.refresh()
  }
}
