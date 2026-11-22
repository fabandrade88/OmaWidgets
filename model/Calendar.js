.import "DateTime.js" as DateTime

// What is coming up: the events Ical.js read, repeats expanded, in order, and
// said the way the calendar card shows them.
//
// Every loop here is bounded. A repeat rule comes from a file anyone could have
// written, and "every day since 1970, forever" must cost no more than a few
// thousand steps however far ahead the card looks.

var DAY = 86400000
var MAX_STEPS = 3000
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

// Each time a repeating event happens that overlaps [from, to), at most `limit`.
function occurrences(ev, from, to, limit) {
  var r = ev.rule, length = ev.end - ev.start, out = [], seen = 0
  // Without a count, the periods before `from` cannot matter, so a daily or
  // weekly rule starts close to it instead of walking there one step at a time.
  var period = r.freq === "DAILY" ? r.interval * DAY : (r.freq === "WEEKLY" ? 7 * r.interval * DAY : 0)
  var n = r.count === 0 && period > 0 && from - length > ev.start
    ? Math.max(0, Math.floor((from - length - ev.start) / period) - 1) : 0
  for (var step = 0; step < MAX_STEPS; step++, n++) {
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
  // An edited occurrence is its own event, with a RECURRENCE-ID naming the one
  // it replaces, so that one is taken out of the series.
  var moved = {}
  for (var i = 0; i < list.length; i++) {
    if (list[i].recurrenceId > 0 && list[i].uid !== "") {
      (moved[list[i].uid] = moved[list[i].uid] || []).push(list[i].recurrenceId)
    }
  }
  var out = []
  for (var j = 0; j < list.length; j++) {
    var ev = list[j]
    if (ev.rule && ev.recurrenceId === 0) {
      var own = Object.prototype.hasOwnProperty.call(moved, ev.uid) ? moved[ev.uid] : []
      var series = { title: ev.title, location: ev.location, start: ev.start, end: ev.end, allDay: ev.allDay,
        rule: ev.rule, exdates: ev.exdates.concat(own) }
      out = out.concat(occurrences(series, now, to, max))
    } else if (ev.end > now && ev.start < to) {
      out.push({ title: ev.title, location: ev.location, start: ev.start, end: ev.end, allDay: ev.allDay })
    }
  }
  out.sort(function (a, b) { return (a.start - b.start) || (a.allDay === b.allDay ? 0 : (a.allDay ? -1 : 1)) })
  return out.slice(0, max)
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
    DAY: DAY, MAX_STEPS: MAX_STEPS, periodStarts: periodStarts, occurrences: occurrences,
    agenda: agenda, dayLabel: dayLabel, shortDayLabel: shortDayLabel, timeLabel: timeLabel, countdown: countdown, upNext: upNext
  }
}
