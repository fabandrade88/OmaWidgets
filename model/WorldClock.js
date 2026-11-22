.import "DateTime.js" as DateTime

// The clock card: the local time, and the same moment in the other zones the
// `clockZones` setting names.
//
// The shell's JavaScript has no time zone data, so each zone's offset comes
// from scripts/omawidgets-zones, which asks the system's tzdata. This file turns
// those offsets into times, and says them.

var MAX_ZONES = 4
var ZONE = /^[A-Za-z][A-Za-z0-9_+-]*(\/[A-Za-z0-9_+-]+){0,2}$/
var DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
var MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August",
  "September", "October", "November", "December"]

// An IANA name, shaped like one: the same rule the helper applies before it
// looks the file up, so a setting that fails here never reaches it.
function isZone(name) {
  return typeof name === "string" && name.length <= 48 && ZONE.test(name)
}

// The zones a stored list names, valid and once each, at most MAX_ZONES.
function zones(raw) {
  var list = raw && typeof raw.length === "number" && typeof raw !== "string" ? raw : []
  var out = []
  for (var i = 0; i < list.length && i < 64 && out.length < MAX_ZONES; i++) {
    var name = String(list[i] === undefined || list[i] === null ? "" : list[i]).trim()
    if (isZone(name) && out.indexOf(name) === -1) out.push(name)
  }
  return out
}

// "America/Argentina/Buenos_Aires" says "Buenos Aires".
function city(zone) {
  var parts = String(zone).split("/")
  return parts[parts.length - 1].replace(/_/g, " ")
}

// The helper's output as offsets in minutes east of UTC, one per zone asked
// for, in order; null for a zone it could not find.
function parseOffsets(text, count) {
  var out = []
  for (var n = 0; n < count; n++) out.push(null)
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length && i < 64; i++) {
    var m = /^(\d+)\t([+-])(\d{2})(\d{2})$/.exec(lines[i])
    if (!m) continue
    var index = +m[1]
    var minutes = (+m[3]) * 60 + (+m[4])
    if (index < count && +m[3] <= 14 && +m[4] < 60) out[index] = m[2] === "-" ? -minutes : minutes
  }
  return out
}

// A Date whose local fields read as the time in a zone `offset` minutes east of
// UTC. Only its fields mean anything: it is for formatting, not arithmetic.
// Built from the UTC fields, so this zone's own daylight saving does not leak in.
function shifted(now, offset) {
  var u = new Date(now + offset * 60000)
  return new Date(u.getUTCFullYear(), u.getUTCMonth(), u.getUTCDate(),
    u.getUTCHours(), u.getUTCMinutes(), u.getUTCSeconds())
}

// How far a zone is from here: "+8h", "−3h 30m", "same time".
function difference(now, offset) {
  var diff = offset - (-new Date(now).getTimezoneOffset())
  if (diff === 0) return "same time"
  var sign = diff > 0 ? "+" : "−"
  var abs = Math.abs(diff)
  var h = Math.floor(abs / 60), m = abs % 60
  return sign + (h > 0 ? h + "h" : "") + (m > 0 ? (h > 0 ? " " : "") + m + "m" : "")
}

// "tomorrow" or "yesterday" when the zone's date is not today's here.
function dayHint(now, offset) {
  var here = new Date(now)
  var there = shifted(now, offset)
  var a = Date.UTC(here.getFullYear(), here.getMonth(), here.getDate())
  var b = Date.UTC(there.getFullYear(), there.getMonth(), there.getDate())
  return b > a ? "tomorrow" : (b < a ? "yesterday" : "")
}

function time(date, format, seconds) {
  var text = DateTime.formatTime(date, format)
  if (!seconds) return text
  var s = (date.getSeconds() < 10 ? "0" : "") + date.getSeconds()
  return text.replace(/^(\d+:\d+)/, "$1:" + s)
}

// "Sunday, 22 November".
function longDate(date) {
  return DAYS[date.getDay()] + ", " + date.getDate() + " " + MONTHS[date.getMonth()]
}

// The ISO 8601 week: weeks start on Monday, and week 1 holds the first Thursday.
function isoWeek(date) {
  var d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()))
  var day = d.getUTCDay() || 7
  d.setUTCDate(d.getUTCDate() + 4 - day)
  var yearStart = Date.UTC(d.getUTCFullYear(), 0, 1)
  return Math.ceil(((d.getTime() - yearStart) / 86400000 + 1) / 7)
}

// Hand angles in degrees from twelve o'clock, for the analog face.
function hands(date) {
  var s = date.getSeconds(), m = date.getMinutes() + s / 60, h = (date.getHours() % 12) + m / 60
  return { hour: h * 30, minute: m * 6, second: s * 6 }
}

if (typeof module !== "undefined") {
  module.exports = {
    MAX_ZONES: MAX_ZONES, isZone: isZone, zones: zones, city: city, parseOffsets: parseOffsets,
    shifted: shifted, difference: difference, dayHint: dayHint, time: time, longDate: longDate,
    isoWeek: isoWeek, hands: hands
  }
}
