import QtQuick

// The samplers of the cards added after the first six, held together so the
// service stays a list of what it owns. This object is the `hub` the surfaces
// hand down to the cards: a card reads `hub.calendar`, and nothing in between
// needs to know it exists.
//
// Each sampler runs only while its card is switched on and someone could see
// it, so a card left off costs nothing but this file being loaded.
Item {
  id: root

  property var config: ({})
  property bool sampling: false
  property int intervalMs: 2000

  readonly property alias calendar: calendarService
  readonly property alias notes: notesService
  readonly property alias storage: storageService
  readonly property alias clock: clockService
  readonly property alias weather: weatherService
  readonly property alias photos: photosService
  readonly property alias shortcuts: shortcutsService

  // A card asking for one of its options to change. Only the bar widget
  // writes settings, so this is passed on, and it checks the key again.
  signal optionRequested(string key, var value)
  // The card whose options are showing, so that opening one closes another.
  property string optionsCard: ""
  function requestOption(key, value) { root.optionRequested(key, value) }

  function showing(id) {
    return !!config.cards && config.cards.indexOf(id) !== -1
  }

  function refresh() {
    calendarService.refresh()
    storageService.refresh()
    clockService.refresh()
    weatherService.refresh()
    photosService.refresh()
  }

  CalendarService {
    id: calendarService
    config: root.config
    active: root.sampling && root.showing("calendar")
  }

  // Always loaded, because it costs one watched file and `appendNote` should
  // work whether the card is showing or not; it only looks for notes added
  // from outside while the card is on screen.
  NotesService {
    id: notesService
    active: root.sampling && root.showing("notes")
  }

  StorageService {
    id: storageService
    active: root.sampling && root.showing("storage")
    intervalMs: root.intervalMs
  }

  ClockService {
    id: clockService
    config: root.config
    active: root.sampling && root.showing("clock")
  }

  WeatherService {
    id: weatherService
    config: root.config
    active: root.sampling && root.showing("weather")
  }

  PhotosService {
    id: photosService
    config: root.config
    active: root.sampling && root.showing("photos")
  }

  // Nothing to sample: it only runs what a click asks for.
  ShortcutsService {
    id: shortcutsService
    config: root.config
  }
}
