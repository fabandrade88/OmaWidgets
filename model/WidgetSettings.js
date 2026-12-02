.import "Coerce.js" as Coerce
.import "WorldClock.js" as WorldClock
.import "Weather.js" as Weather
.import "Shortcuts.js" as Shortcuts

// Settings for the cards added after the first six, read the same way as the
// rest: every value coerced, bounded, and anything unrecognised replaced by its
// default. Kept apart from Settings.js so each card's options sit together and
// neither file outgrows the line limit; Settings.normalize merges these in.

var DEFAULTS = {
  // Calendar: a folder of .ics files, searched a few levels deep. Empty means
  // the usual places — see CalendarService.
  calendarPath: "",
  calendarDays: 7,
  // Clock: up to four IANA zones beside the local time, and whether the
  // seconds show, which costs a redraw a second while the card is up.
  clockZones: [],
  clockSeconds: false,
  // Weather: "latitude,longitude" or a city name. Empty means the city of the
  // system's time zone, read on this machine; never guessed from the IP
  // address. The place name is only a label.
  weatherLocation: "",
  weatherPlace: "",
  weatherUnits: "metric",
  // Photos: a folder of pictures, empty for ~/Pictures, and how many minutes
  // each one stays.
  photosPath: "",
  photosMinutes: 5,
  // Shortcuts: ids from the fixed table in Shortcuts.js, never commands.
  shortcuts: ["terminal", "browser", "files", "screenshot", "lock", "nightlight"]
}

// Every widget setting read from `source`, written onto `out`.
function read(source, out) {
  var s = source && typeof source === "object" ? source : {}
  out.calendarPath = Coerce.path(s.calendarPath)
  out.calendarDays = Coerce.int(s.calendarDays, DEFAULTS.calendarDays, 1, 31)
  out.clockZones = WorldClock.zones(Coerce.asList(s.clockZones))
  out.clockSeconds = Coerce.bool(s.clockSeconds, DEFAULTS.clockSeconds)
  out.weatherLocation = Weather.cleanLocation(s.weatherLocation)
  out.weatherPlace = Coerce.text(s.weatherPlace, 40)
  out.weatherUnits = Coerce.choice(s.weatherUnits, Weather.UNITS, DEFAULTS.weatherUnits)
  out.photosPath = Coerce.path(s.photosPath)
  out.photosMinutes = Coerce.int(s.photosMinutes, DEFAULTS.photosMinutes, 1, 1440)
  out.shortcuts = Shortcuts.list(s.shortcuts)
  return out
}

if (typeof module !== "undefined") {
  module.exports = { DEFAULTS: DEFAULTS, read: read }
}
