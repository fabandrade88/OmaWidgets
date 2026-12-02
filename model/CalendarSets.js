// Sets of times for the calendar's expansion: the dates a series skips, and the
// occurrences edited into events of their own. Looked up rather than scanned,
// so the cost of a skipped date does not grow with how many there are.

var YEAR = 366 * 86400000
// Overrides kept per UID: the same ceiling as EXDATE.
var MAX_OVERRIDES = 500

// A set of times, as keys on an object with no prototype: only those in
// [from, to), when given, since a date outside the window skips nothing shown.
// Building keys is the costly part under the shell's engine, so a file of
// hundreds of series, each skipping hundreds of dates, builds next to none.
function timeSet(times, from, to) {
  var set = Object.create(null)
  var lo = from > 0 ? from : -Infinity, hi = to > 0 ? to : Infinity
  for (var i = 0; i < times.length && i < MAX_OVERRIDES; i++)
    if (times[i] >= lo && times[i] < hi) set["t:" + times[i]] = true
  return set
}

// An edited occurrence is its own event, with a RECURRENCE-ID naming the one
// it replaces, so that one is taken out of its series. Per UID, as a set of
// times: only those near the window can matter, and at most 500 are kept.
// Keyed with a prefix: a UID is text from the file, and "__proto__" or
// "toString" is a valid one.
function overrides(list, from, to) {
  var moved = Object.create(null)
  for (var i = 0; i < list.length; i++) {
    var rid = list[i].recurrenceId
    if (!(rid > 0) || list[i].uid === "" || rid < from || rid >= to) continue
    var key = "u:" + list[i].uid
    var entry = moved[key] || (moved[key] = { count: 0, times: Object.create(null) })
    if (entry.count >= MAX_OVERRIDES) continue
    entry.count++
    entry.times["t:" + rid] = true
  }
  return moved
}

if (typeof module !== "undefined") {
  module.exports = { YEAR: YEAR, MAX_OVERRIDES: MAX_OVERRIDES, timeSet: timeSet, overrides: overrides }
}
