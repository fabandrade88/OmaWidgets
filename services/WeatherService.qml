import QtQuick
import "../model/Weather.js" as Weather

// The weather card's forecast, from Open-Meteo.
//
// The request goes through scripts/omawidgets-fetch like every other fetch in
// this plugin: curl bounds the answer at 32 KB and eight seconds, and what
// comes back is a small local file, read under the same cap and parsed field by
// field. Asked every thirty minutes while the card is on screen, and when the
// location or units change; never while nothing shows it, and never without a
// location the user typed.
Item {
  id: root

  property var config: ({})
  property bool active: false

  readonly property string url: Weather.url(config.weatherLocation, config.weatherUnits)
  readonly property bool configured: url !== ""
  readonly property bool busy: fetcher.busy

  property var current: null
  property var days: []
  property string error: ""
  property real updatedAt: 0
  property string fetchedUrl: ""
  property string shownUrl: ""
  property bool pending: false

  // A fetch already running is let finish and the next one queued behind it:
  // stopping a Process and starting it again in the same breath does not
  // restart it, and every settings write would otherwise do exactly that.
  function refresh() {
    if (!active || !configured) return
    if (fetcher.busy) { pending = true; return }
    pending = false
    fetchedUrl = url
    fetcher.get(url)
  }

  function settle() {
    if (pending) refresh()
  }

  // A forecast younger than fifteen minutes for the same place is kept rather
  // than asked for again, so showing and hiding the card costs nothing.
  function refreshIfStale() {
    if (fetchedUrl !== url || Date.now() - updatedAt > 15 * 60000) refresh()
  }

  // Every settings write re-evaluates `url`, so only a real change of place or
  // units forgets the forecast shown.
  onUrlChanged: {
    if (url === shownUrl) return
    shownUrl = url
    current = null
    days = []
    error = ""
    refreshIfStale()
  }
  onActiveChanged: if (active) refreshIfStale()

  Fetcher {
    id: fetcher
    name: "weather"
    maxBytes: Weather.MAX_BODY
    onFetched: function (path) {
      forecastFile.path = path
      forecastFile.reload()
      root.settle()
    }
    onFailed: function (code) {
      root.error = code === 7 ? "The forecast was too large to be one" : "Could not reach Open-Meteo"
      root.settle()
    }
  }

  GuardedFile {
    id: forecastFile
    maxBytes: Weather.MAX_BODY
    onTextLoaded: function (body) {
      // A forecast for a place no longer asked about is not shown.
      if (root.fetchedUrl !== root.url) return
      var parsed = Weather.parse(body)
      if (!parsed) { root.error = "Open-Meteo answered with something else"; return }
      root.current = parsed.current
      root.days = parsed.days
      root.error = ""
      root.updatedAt = Date.now()
    }
  }

  Timer {
    interval: 30 * 60000
    repeat: true
    running: root.active && root.configured
    onTriggered: root.refresh()
  }
}
