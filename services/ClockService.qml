import QtQuick
import Quickshell.Io
import "../model/WorldClock.js" as WorldClock

// The clock card's time, and each world clock's offset from UTC.
//
// The time ticks once a second when the seconds are shown and once a minute,
// on the minute, when they are not. Offsets change only when some zone starts
// or ends daylight saving, so they are asked for when the zones change and
// then on every hour, which is when such a change happens.
Item {
  id: root

  property var config: ({})
  property bool active: false

  readonly property var zones: config.clockZones || []
  readonly property bool seconds: config.clockSeconds === true
  readonly property string scriptPath: localPath(Qt.resolvedUrl("../scripts/omawidgets-zones"))

  property real now: Date.now()
  property var offsets: []
  property real lastAsked: 0

  // Same rule as HardwareProbe: the script's path is this file's own location.
  function localPath(url) {
    var text = String(url || "")
    return text.indexOf("file://") === 0 ? decodeURIComponent(text.substring(7)) : ""
  }

  function refresh() {
    if (asker.running || scriptPath === "") return
    if (zones.length === 0) { offsets = []; return }
    // Zones were checked by WorldClock.zones when settings were read; the
    // helper checks them again before it looks anything up.
    asker.command = ["bash", "--", scriptPath].concat(zones)
    lastAsked = Date.now()
    asker.running = true
  }

  function tick() {
    var previous = now
    now = Date.now()
    // On the hour, or after a suspend that skipped one.
    if (new Date(now).getHours() !== new Date(previous).getHours() || now - lastAsked > 3600000) refresh()
    ticker.interval = seconds ? 1000 - (now % 1000) + 5 : 60000 - (now % 60000) + 50
  }

  onZonesChanged: refresh()
  onSecondsChanged: tick()
  onActiveChanged: if (active) { tick(); refresh() }

  Process {
    id: asker
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.offsets = WorldClock.parseOffsets(text, root.zones.length)
    }
  }

  // Rearmed on every tick, so it lands just after the second or the minute
  // turns rather than drifting through it.
  Timer {
    id: ticker
    interval: 1000
    repeat: true
    running: root.active
    onTriggered: root.tick()
  }
}
