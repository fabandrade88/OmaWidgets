import QtQuick
import Quickshell.Io
import "../model/Weather.js" as Weather
import "../model/Place.js" as Place

// The weather card's forecast, from Open-Meteo.
//
// The request goes through scripts/omawidgets-fetch like every other fetch in
// this plugin: curl bounds the answer at 32 KB and eight seconds, and what
// comes back is a small local file, read under the same cap and parsed field by
// field. Asked every thirty minutes while the card is on screen, and when the
// location or units change; never while nothing shows it.
//
// Where comes first (Place.js): typed coordinates as they are; nothing typed,
// the city of the system's time zone, read from tzdata here; a city name,
// looked up once with Open-Meteo's geocoding and kept until the name changes.
Item {
  id: root

  property var config: ({})
  property bool active: false

  readonly property string location: Weather.cleanLocation(config.weatherLocation)
  readonly property string mode: Weather.mode(location)
  readonly property var at: mode === "coords" ? Weather.location(location)
    : mode === "auto" ? here
    : foundFor === location ? found : null
  readonly property string url: Weather.urlAt(at, config.weatherUnits)
  readonly property bool configured: url !== ""
  readonly property bool busy: fetcher.busy || geocoder.busy || hereReader.running
  // Still finding where, as against having nowhere to ask about.
  readonly property bool locating: !configured && error === ""
    && (mode === "name" || (mode === "auto" && hereAt === 0))
  // What the card is titled when the user has not named it.
  readonly property string placeName: config.weatherPlace ? config.weatherPlace
    : at && at.name ? at.name : ""

  property var here: null
  property real hereAt: 0
  property var found: null
  property string foundFor: ""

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
    locate()
    // url, not configured: this runs inside onUrlChanged, before bindings that
    // read url have caught up.
    if (!active || url === "") return
    if (fetcher.busy) { pending = true; return }
    pending = false
    fetchedUrl = url
    fetcher.get(url)
  }

  // Finds the place, if this mode needs finding and it is not known yet. The
  // time zone is looked at again after an hour, in case it was changed.
  function locate() {
    if (!active) return
    if (mode === "auto" && !hereReader.running && (hereAt === 0 || Date.now() - hereAt > 3600000))
      hereReader.running = true
    if (mode === "name" && foundFor !== location && !geocoder.busy) {
      asking = location
      geocoder.get(Place.geocodeUrl(location))
    }
  }

  property string asking: ""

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
  onLocationChanged: { error = ""; locate() }
  onUrlChanged: {
    if (url === shownUrl) return
    shownUrl = url
    current = null
    days = []
    error = ""
    refreshIfStale()
  }
  onActiveChanged: if (active) { locate(); refreshIfStale() }

  Process {
    id: hereReader
    // Through bash, like the other helpers, so a lost exec bit does not matter.
    command: ["bash", "--", decodeURIComponent(String(Qt.resolvedUrl("../scripts/omawidgets-zones")).substring(7)), "--here"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.here = Place.parseHere(text)
        root.hereAt = Date.now()
      }
    }
  }

  Fetcher {
    id: geocoder
    name: "place"
    maxBytes: Place.MAX_BODY
    onFetched: function (path) {
      placeFile.path = path
      placeFile.reload()
    }
    onFailed: function (code) {
      root.error = "Could not reach Open-Meteo to find " + root.asking
    }
  }

  GuardedFile {
    id: placeFile
    maxBytes: Place.MAX_BODY
    onTextLoaded: function (body) {
      // A name changed while it was being looked up: look up the new one.
      if (root.asking !== root.location) { root.locate(); return }
      var place = Place.parseGeocode(body)
      root.found = place
      root.foundFor = root.asking
      root.error = place ? "" : "No place called " + root.asking
    }
  }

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
