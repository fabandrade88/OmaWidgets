// Reading iCalendar (RFC 5545) text into plain events.
//
// The text is whatever .ics files sit in the calendar folder: written by a sync
// tool, an export, or by hand, so every field is optional and anything malformed
// is skipped rather than trusted. Only what the calendar card shows is kept —
// a title, a start, an end, a place, and enough of the repeat rule to expand it.
//
// Times. A UTC time (a trailing Z) is exact. A time with a TZID, or none, is read
// as local time: right for the calendars people keep in their own zone, and an
// hour off for an event pinned to another one, which needs zone data this file
// does not carry. A date with no time is an all-day event.

var MAX_EVENTS = 5000
var MAX_TEXT = 200

// Lines folded over several physical lines (RFC 5545, section 3.1) are joined first.
function unfold(text) {
  return String(text || "").replace(/\r\n?/g, "\n").replace(/\n[ \t]/g, "").split("\n")
}

// The properties whose parameters are read (TZID, VALUE=DATE); every other
// line's parameters are skipped unparsed. And a line longer than any real
// property is not looked at at all, except EXDATE, which can list many dates.
var TIMED = { "DTSTART": true, "DTEND": true, "EXDATE": true, "RECURRENCE-ID": true }
var MAX_LINE = 8192
// 500 dates, the most an event keeps, with room for a time zone each.
var MAX_EXDATE_LINE = 32768
var MAX_EXDATES = 10000

// NAME;PARAM=x;PARAM=y:VALUE, with the parameters as a map of upper-case keys.
function contentLine(line) {
  if (line.length > (/^EXDATE[;:]/i.test(line) ? MAX_EXDATE_LINE : MAX_LINE)) return null
  // Most lines quote nothing, and indexOf is far cheaper than walking them.
  var plain = line.indexOf("\"") === -1
  var colon = plain ? line.indexOf(":") : -1, quoted = false
  for (var i = 0; !plain && i < line.length; i++) {
    var ch = line.charAt(i)
    if (ch === "\"") quoted = !quoted
    else if (ch === ":" && !quoted) { colon = i; break }
  }
  if (colon <= 0) return null
  var head = line.slice(0, colon).split(";", 17)
  var params = {}
  for (var j = 1; j < head.length && TIMED[head[0].toUpperCase()] === true; j++) {
    var eq = head[j].indexOf("=")
    if (eq > 0) params[head[j].slice(0, eq).toUpperCase()] = head[j].slice(eq + 1).replace(/"/g, "")
  }
  return { name: head[0].toUpperCase(), params: params, value: line.slice(colon + 1) }
}

// TEXT values escape commas, semicolons, backslashes and newlines.
function textValue(value) {
  return String(value).replace(/\\[nN]/g, " ").replace(/\\([,;\\])/g, "$1")
    .replace(/[\u202A-\u202E\u2066-\u2069]/g, "")
    .replace(/[\u200B-\u200F\u061C\uFEFF\u00AD]/g, "")
    .replace(/[\u0000-\u001F\u007F-\u009F\u2028\u2029]/g, " ").replace(/\s+/g, " ").trim().slice(0, MAX_TEXT)
}

// A DATE or DATE-TIME as { at: ms, allDay }, or null for anything else.
function timeValue(value, params) {
  var m = /^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})(Z?))?$/.exec(String(value).trim())
  if (!m) return null
  var y = +m[1], mo = +m[2] - 1, d = +m[3]
  // A day the month does not have, 30 February say, is refused, not rolled over.
  if (mo > 11 || d < 1 || y < 1900 || y > 2200 || new Date(y, mo, d).getDate() !== d) return null
  if (m[4] === undefined) return { at: new Date(y, mo, d).getTime(), allDay: true }
  var h = +m[4], mi = +m[5], s = +m[6]
  if (h > 23 || mi > 59 || s > 60) return null
  var at = m[7] === "Z" ? Date.UTC(y, mo, d, h, mi, s) : new Date(y, mo, d, h, mi, s).getTime()
  return { at: at, allDay: false }
}

// An ISO 8601 duration (P1D, PT1H30M, P2W) in milliseconds, or 0.
function durationValue(value) {
  var m = /^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$/.exec(String(value).trim())
  if (!m) return 0
  var ms = (((+(m[2] || 0) * 7 + +(m[3] || 0)) * 24 + +(m[4] || 0)) * 60 + +(m[5] || 0)) * 60000 + +(m[6] || 0) * 1000
  return m[1] === "-" ? 0 : Math.min(ms, 366 * 86400000)
}

var FREQS = ["DAILY", "WEEKLY", "MONTHLY", "YEARLY"]
var DAYS = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"]

// The parts of RRULE the card expands. Anything it does not understand leaves
// the rule as its bare frequency, which shows the event too often rather than
// not at all.
function ruleValue(value) {
  var rule = { freq: "", interval: 1, count: 0, until: 0, byDay: [] }
  var parts = String(value).split(";")
  for (var i = 0; i < parts.length && i < 32; i++) {
    var kv = parts[i].split("=")
    var key = String(kv[0]).toUpperCase(), v = String(kv[1] || "").toUpperCase()
    if (key === "FREQ" && FREQS.indexOf(v) !== -1) rule.freq = v
    else if (key === "INTERVAL") rule.interval = Math.max(1, Math.min(1000, parseInt(v, 10) || 1))
    else if (key === "COUNT") rule.count = Math.max(0, Math.min(5000, parseInt(v, 10) || 0))
    else if (key === "UNTIL") { var u = timeValue(v, {}); rule.until = u ? u.at + (u.allDay ? 86399999 : 0) : 0 }
    else if (key === "BYDAY") {
      v.split(",").forEach(function (d) {
        var day = DAYS.indexOf(d.replace(/^[+-]?\d+/, ""))
        if (day !== -1 && rule.byDay.indexOf(day) === -1) rule.byDay.push(day)
      })
    }
  }
  return rule.freq === "" ? null : rule
}

// Every VEVENT in `text`, as { uid, title, start, end, allDay, location, rule,
// exdates, recurrenceId }. Cancelled events and events without a start are left
// out, and so is anything past MAX_EVENTS.
function parse(text) {
  var lines = unfold(text)
  var events = []
  var ev = null, depth = 0
  // Skipped dates across everything read at once. A real calendar has a few
  // hundred; parsing each costs, so a folder built of them stops counting.
  var exdatesLeft = MAX_EXDATES
  for (var i = 0; i < lines.length && events.length < MAX_EVENTS; i++) {
    var line = contentLine(lines[i])
    if (!line) continue
    var value = line.value.toUpperCase()
    if (line.name === "BEGIN") {
      if (value === "VEVENT" && ev === null) { ev = { uid: "", title: "", exdates: [], status: "" }; depth = 0 }
      else if (ev !== null) depth++
      continue
    }
    if (line.name === "END") {
      if (ev !== null && depth > 0) { depth--; continue }
      if (value === "VEVENT" && ev !== null) {
        if (ev.start && ev.status !== "CANCELLED") events.push(finish(ev))
        ev = null
      }
      continue
    }
    // Properties of a nested component, an alarm say, are not the event's.
    if (ev === null || depth > 0) continue
    if (line.name === "UID") ev.uid = textValue(line.value)
    else if (line.name === "SUMMARY") ev.title = textValue(line.value)
    else if (line.name === "LOCATION") ev.location = textValue(line.value)
    else if (line.name === "STATUS") ev.status = value.trim()
    else if (line.name === "DTSTART") ev.start = timeValue(line.value, line.params)
    else if (line.name === "DTEND") ev.end = timeValue(line.value, line.params)
    else if (line.name === "DURATION") ev.duration = durationValue(line.value)
    else if (line.name === "RRULE") ev.rule = ruleValue(line.value)
    else if (line.name === "RECURRENCE-ID") ev.recurrenceId = timeValue(line.value, line.params)
    else if (line.name === "EXDATE") {
      // The ceiling is per date, not per line: one line can list thousands.
      var parts = line.value.split(",", 500)
      for (var p = 0; p < parts.length && ev.exdates.length < 500 && exdatesLeft-- > 0; p++) {
        var x = timeValue(parts[p], line.params)
        if (x) ev.exdates.push(x.at)
      }
    }
  }
  return events
}

// An event with an end, however its file said it. An all-day event with neither
// lasts its one day; a timed one is a moment.
function finish(ev) {
  var start = ev.start.at
  var end = ev.end && ev.end.at > start ? ev.end.at
    : (ev.duration > 0 ? start + ev.duration : start + (ev.start.allDay ? 86400000 : 0))
  return {
    uid: ev.uid, title: ev.title || "(no title)", location: ev.location || "",
    start: start, end: end, allDay: ev.start.allDay, rule: ev.rule || null,
    exdates: ev.exdates, recurrenceId: ev.recurrenceId ? ev.recurrenceId.at : 0
  }
}

if (typeof module !== "undefined") {
  module.exports = {
    MAX_EVENTS: MAX_EVENTS, unfold: unfold, contentLine: contentLine, textValue: textValue,
    timeValue: timeValue, durationValue: durationValue, ruleValue: ruleValue, parse: parse
  }
}
