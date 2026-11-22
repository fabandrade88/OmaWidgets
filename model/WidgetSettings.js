.import "Coerce.js" as Coerce

// Settings for the cards added after the first six, read the same way as the
// rest: every value coerced, bounded, and anything unrecognised replaced by its
// default. Kept apart from Settings.js so each card's options sit together and
// neither file outgrows the line limit; Settings.normalize merges these in.

var DEFAULTS = {
  // Calendar: a folder of .ics files, searched a few levels deep. Empty means
  // the usual places — see CalendarService.
  calendarPath: "",
  calendarDays: 7
}

// Every widget setting read from `source`, written onto `out`.
function read(source, out) {
  var s = source && typeof source === "object" ? source : {}
  out.calendarPath = Coerce.path(s.calendarPath)
  out.calendarDays = Coerce.int(s.calendarDays, DEFAULTS.calendarDays, 1, 31)
  return out
}

if (typeof module !== "undefined") {
  module.exports = { DEFAULTS: DEFAULTS, read: read }
}
