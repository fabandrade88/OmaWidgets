.import "DateTime.js" as DateTime

// What is coming up: the events Ical.js read, repeats expanded, in order, and
// said the way the calendar card shows them.
//
// Every loop here is bounded. A repeat rule comes from a file anyone could have
// written, and "every day since 1970, forever" must cost no more than a few
// thousand steps however far ahead the card looks, and a whole file of them
// no more than MAX_TOTAL_STEPS between them.

var DAY = 86400000
var MAX_STEPS = 3000
// Periods walked across every event in one agenda, together.
var MAX_TOTAL_STEPS = 20000
var WEEKDAY_NAMES = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

// The start times a rule yields in its `n`th period, earliest first. Computed
// from the calendar date rather than by adding milliseconds, so a daylight
// saving change does not shift a 9:00 meeting to 8:00.
function periodStarts(ev, n) {
  var s = new Date(ev.start), r = ev.rule, k = n * r.interval
  var y = s.getFullYear(), mo = s.getMonth(), d = s.getDate()
  var h = s.getHours(), mi = s.getMinutes(), se = s.getSeconds()
  if (r.freq === "DAILY") return [new Date(y, mo, d + k, h, mi, se).getTime()]
  if (r.freq === "WEEKLY") {
    var days = r.byDay.length > 0 ? r.byDay.slice().sort(function (a, b) { return a - b }) : [s.getDay()]
    var sunday = d - s.getDay() + 7 * k
    return days.map(function (day) { return new Date(y, mo, sunday + day, h, mi, se).getTime() })
  }
  // A month or year without the day — the 31st, the 29th of February — is
  // skipped, as RFC 5545 says, rather than moved.
  if (r.freq === "MONTHLY") {
    var m = new Date(y, mo + k, d, h, mi, se)
    return m.getDate() === d ? [m.getTime()] : []
  }
  var yr = new Date(y + k, mo, d, h, mi, se)
  return yr.getMonth() === mo ? [yr.getTime()] : []
}

// The period a walk can start from without missing anything: the one just
// before `from`, found by arithmetic rather than by stepping there, and how
// many occurrences a COUNT rule has used up by then. Returns { n, seen }, or
// null when the count cannot be known without walking — a monthly rule on a
// day some months lack, a yearly one on 29 February — and the walk starts at 0.
function skipTo(ev, from) {
  var r = ev.rule, s = new Date(ev.start), f = new Date(from)
  if (!(from > ev.start)) return { n: 0, seen: 0 }
  var periods
  if (r.freq === "DAILY") periods = Math.floor((from - ev.start) / (r.interval * DAY))
  else if (r.freq === "WEEKLY") periods = Math.floor((from - ev.start) / (7 * r.interval * DAY))
  else if (r.freq === "MONTHLY")
    periods = Math.floor(((f.getFullYear() - s.getFullYear()) * 12 + f.getMonth() - s.getMonth()) / r.interval)
  else periods = Math.floor((f.getFullYear() - s.getFullYear()) / r.interval)
  // One period back, for an event that started before `from` and is still on,
  // and for a daylight saving hour either way.
  var n = Math.max(0, periods - 1)
  if (r.count === 0 || n === 0) return { n: n, seen: 0 }
  if (r.freq === "DAILY") return { n: n, seen: n }
  if (r.freq === "WEEKLY") {
    // The first week can hold chosen days before the start, which do not count.
    var early = periodStarts(ev, 0).filter(function (at) { return at < ev.start }).length
    return { n: n, seen: n * periodStarts(ev, 0).length - early }
  }
  if (r.freq === "MONTHLY" && s.getDate() <= 28) return { n: n, seen: n }
  if (r.freq === "YEARLY" && !(s.getMonth() === 1 && s.getDate() === 29)) return { n: n, seen: n }
  return null
}

// Each time a repeating event happens that overlaps [from, to), at most `limit`.
// `budget.left` is shared by every event in one agenda, so a file of five
// thousand rules costs no more than one long one.
function occurrences(ev, from, to, limit, budget) {
  var r = ev.rule, length = ev.end - ev.start, out = []
  var start = skipTo(ev, from - length) || { n: 0, seen: 0 }
  var n = start.n, seen = start.seen
  if (r.count > 0 && seen >= r.count) return out
  for (var step = 0; step < MAX_STEPS; step++, n++) {
    if (budget && budget.left-- <= 0) return out
    var starts = periodStarts(ev, n)
    for (var i = 0; i < starts.length; i++) {
      var at = starts[i]
      if (!isFinite(at) || at < ev.start) continue
      if (r.until > 0 && at > r.until) return out
      if (r.count > 0 && ++seen > r.count) return out
      if (at >= to) return out
      if (at + length > from && ev.exdates.indexOf(at) === -1) {
        out.push({ title: ev.title, location: ev.location, start: at, end: at + length, allDay: ev.allDay })
        if (out.length >= limit) return out
      }
    }
  }
  return out
}

// Everything between `now` and the end of the day `days` from today, earliest
// first, at most `limit`. An event already under way counts.
function agenda(events, now, days, limit) {
  var list = events && typeof events.length === "number" ? events : []
  var max = limit > 0 ? Math.min(limit, 200) : 40
  var today = new Date(now)
  var to = new Date(today.getFullYear(), today.getMonth(), today.getDate() + Math.max(1, days)).getTime()
  var budget = { left: MAX_TOTAL_STEPS }
  // An edited occurrence is its own event, with a RECURRENCE-ID naming the one
  // it replaces, so that one is taken out of the series. Keyed with a prefix:
  // a UID is text from the file, and "__proto__" or "toString" is a valid one.
  var moved = {}
  for (var i = 0; i < list.length; i++) {
    if (list[i].recurrenceId > 0 && list[i].uid !== "") {
      var key = "u:" + list[i].uid
      if (!Object.prototype.hasOwnProperty.call(moved, key)) moved[key] = []
      moved[key].push(list[i].recurrenceId)
    }
  }
  var out = []
  for (var j = 0; j < list.length; j++) {
    var ev = list[j]
    if (ev.rule && ev.recurrenceId === 0) {
      var own = Object.prototype.hasOwnProperty.call(moved, "u:" + ev.uid) ? moved["u:" + ev.uid] : []
      var series = { title: ev.title, location: ev.location, start: ev.start, end: ev.end, allDay: ev.allDay,
        rule: ev.rule, exdates: ev.exdates.concat(own) }
      var found = occurrences(series, now, to, max, budget)
      for (var k = 0; k < found.length; k++) out.push(found[k])
    } else if (ev.end > now && ev.start < to) {
      out.push({ title: ev.title, location: ev.location, start: ev.start, end: ev.end, allDay: ev.allDay })
    }
  }
  out.sort(function (a, b) { return (a.start - b.start) || (a.allDay === b.allDay ? 0 : (a.allDay ? -1 : 1)) })
  return out.slice(0, max)
}

// What is still to come of an agenda worked out earlier: the minute tick
// filters, and only a change of files or of day expands the rules again.
function remaining(items, now, limit) {
  var list = Array.isArray(items) ? items : []
  var out = []
  for (var i = 0; i < list.length && out.length < limit; i++) if (list[i].end > now) out.push(list[i])
  return out
}

function startOfDay(at) {
  var d = new Date(at)
  return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()
}

// "Today", "Tomorrow", a weekday this week, then the date.
function dayLabel(at, now, dateFmt) {
  var days = Math.round((startOfDay(at) - startOfDay(now)) / DAY)
  if (days <= 0) return "Today"
  if (days === 1) return "Tomorrow"
  if (days < 7) return WEEKDAY_NAMES[new Date(at).getDay()]
  return DateTime.formatDate(new Date(at), dateFmt)
}

// The same, short enough for the list's narrow first column.
function shortDayLabel(at, now, dateFmt) {
  var days = Math.round((startOfDay(at) - startOfDay(now)) / DAY)
  if (days <= 0) return "Today"
  if (days === 1) return "Tmrw"
  var d = new Date(at)
  if (days < 7) return WEEKDAY_NAMES[d.getDay()].slice(0, 3)
  var day = d.getDate(), month = d.getMonth() + 1
  return String(dateFmt).indexOf("MM") === 0 ? month + "/" + day : day + "/" + month
}

function timeLabel(item, timeFmt) {
  if (!item) return ""
  if (item.allDay) return "All day"
  return DateTime.formatTime(new Date(item.start), timeFmt)
}

// How long until it starts, or that it is on now. Empty beyond a day, where the
// day label already says it.
function countdown(item, now) {
  if (!item) return ""
  if (item.start <= now) return item.allDay ? "today" : "now"
  if (item.allDay) return ""
  var minutes = Math.ceil((item.start - now) / 60000)
  if (minutes < 60) return "in " + minutes + " min"
  if (minutes < 24 * 60) {
    var h = Math.floor(minutes / 60), m = minutes % 60
    return "in " + h + " h" + (m > 0 ? " " + m + " min" : "")
  }
  return ""
}

// The one event the card leads with: the next timed one that has not ended, or
// failing that the first thing on the list.
function upNext(items, now) {
  for (var i = 0; i < items.length; i++) if (!items[i].allDay && items[i].end > now) return items[i]
  return items.length > 0 ? items[0] : null
}

if (typeof module !== "undefined") {
  module.exports = {
    DAY: DAY, MAX_STEPS: MAX_STEPS, MAX_TOTAL_STEPS: MAX_TOTAL_STEPS, periodStarts: periodStarts,
    occurrences: occurrences, skipTo: skipTo, remaining: remaining, startOfDay: startOfDay,
    agenda: agenda, dayLabel: dayLabel, shortDayLabel: shortDayLabel, timeLabel: timeLabel, countdown: countdown, upNext: upNext
  }
}
