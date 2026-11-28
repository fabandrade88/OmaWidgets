// The calendar against files built to be slow: thousands of repeat rules that
// started a century ago, counts that run for years, and UIDs that name the
// prototype. The card expands these on the shell's own thread, so the time it
// takes is part of what is tested, and skipping ahead must not change answers.
var t = require("./harness.js")
var Ical = require("../model/Ical.js")
var Calendar = require("../model/Calendar.js")

function local(y, mo, d, h, mi) { return new Date(y, mo - 1, d, h || 0, mi || 0).getTime() }
function vevent(lines) { return "BEGIN:VEVENT\r\n" + lines.join("\r\n") + "\r\nEND:VEVENT\r\n" }
function cal(events) { return "BEGIN:VCALENDAR\r\nVERSION:2.0\r\n" + events.join("") + "END:VCALENDAR\r\n" }
function many(n, lines) { var out = []; for (var i = 0; i < n; i++) out.push(vevent(["UID:e" + i].concat(lines))); return cal(out) }
function timed(fn) { var at = Date.now(); var value = fn(); return { value: value, ms: Date.now() - at } }

var NOW = local(2026, 11, 23, 12)

// --- answers stay right when the walk skips ahead ---------------------------

function first(lines) {
  var items = Calendar.agenda(Ical.parse(cal([vevent(lines)])), NOW, 40, 5)
  return items.length > 0 ? items[0].start : -1
}
t.eq(first(["DTSTART:19000115T090000", "RRULE:FREQ=MONTHLY"]), local(2026, 12, 15, 9), "monthly since 1900, next month")
t.eq(first(["DTSTART:19001123T180000", "RRULE:FREQ=YEARLY"]), local(2026, 11, 23, 18), "yearly since 1900, today")
t.eq(first(["DTSTART:20000305T090000", "RRULE:FREQ=MONTHLY;INTERVAL=3"]), local(2026, 12, 5, 9), "every three months")
t.eq(first(["DTSTART:20000105T090000", "RRULE:FREQ=MONTHLY;INTERVAL=5"]), -1, "every five months, not before February")
t.eq(first(["DTSTART:20200101T090000", "RRULE:FREQ=DAILY;COUNT=5000"]), local(2026, 11, 24, 9), "a long daily count, still running")
t.eq(first(["DTSTART:20200101T090000", "RRULE:FREQ=DAILY;COUNT=10"]), -1, "a short count ended long ago")
t.eq(first(["DTSTART:20261101T090000", "RRULE:FREQ=DAILY;COUNT=30"]), local(2026, 11, 24, 9), "the count's last days")
t.eq(first(["DTSTART:20261101T090000", "RRULE:FREQ=DAILY;COUNT=23"]), -1, "and the day after it ended")
// 2 Nov 2026 is a Monday; Monday and Wednesday, 2 a week from then.
t.eq(first(["DTSTART:20261102T090000", "RRULE:FREQ=WEEKLY;BYDAY=MO,WE;COUNT=8"]), local(2026, 11, 25, 9),
  "a weekly count, its eighth and last time")
t.eq(first(["DTSTART:20261102T090000", "RRULE:FREQ=WEEKLY;BYDAY=MO,WE;COUNT=7"]), -1, "and with one fewer, over")
t.eq(first(["DTSTART:20261104T090000", "RRULE:FREQ=WEEKLY;BYDAY=MO,WE;COUNT=7"]), local(2026, 11, 25, 9),
  "days before the start in the first week do not count")
t.eq(first(["DTSTART:20250131T090000", "RRULE:FREQ=MONTHLY;COUNT=14"]), local(2026, 12, 31, 9),
  "a 31st, where short months are skipped and not counted, is walked")
t.eq(first(["DTSTART:20200229T090000", "RRULE:FREQ=YEARLY"]), -1, "29 February is not within 40 days")
t.eq(first(["DTSTART:20261122T230000", "DTEND:20261123T130000", "RRULE:FREQ=WEEKLY"]), local(2026, 11, 22, 23),
  "an occurrence that began yesterday and is still on counts")

// --- a file built to be slow ------------------------------------------------

var monthly = Ical.parse(many(5000, ["DTSTART:19000101T000000", "RRULE:FREQ=MONTHLY"]))
var r1 = timed(function () { return Calendar.agenda(monthly, NOW, 31, 40) })
t.ok(r1.ms < 300, "5000 monthly rules since 1900 take " + r1.ms + " ms")
t.eq(r1.value.length, 40, "and still give a full list")

var weekly = Ical.parse(many(5000, ["DTSTART:20000101T000000", "RRULE:FREQ=WEEKLY;BYDAY=SU,MO,TU,WE,TH,FR,SA;COUNT=5000"]))
var r2 = timed(function () { return Calendar.agenda(weekly, NOW, 31, 40) })
t.ok(r2.ms < 300, "5000 weekly counts take " + r2.ms + " ms")

var walked = Ical.parse(many(5000, ["DTSTART:19000131T000000", "RRULE:FREQ=MONTHLY;COUNT=99999"]))
var r3 = timed(function () { return Calendar.agenda(walked, NOW, 31, 40) })
t.ok(r3.ms < 300, "5000 rules that must be walked stop at the shared budget, " + r3.ms + " ms")

// --- what is left as the day goes on ---------------------------------------

var day = Calendar.agenda(Ical.parse(cal([
  vevent(["SUMMARY:morning", "DTSTART:20261123T080000", "DTEND:20261123T090000"]),
  vevent(["SUMMARY:evening", "DTSTART:20261123T180000", "DTEND:20261123T190000"])
])), Calendar.startOfDay(NOW), 7, 200)
t.eq(day.length, 2, "the expansion starts at midnight")
t.deep(Calendar.remaining(day, NOW, 40).map(function (e) { return e.title }), ["evening"], "the tick drops what has ended")
t.eq(Calendar.remaining(day, NOW, 0).length, 0, "and keeps to its limit")
t.deep(Calendar.remaining(null, NOW, 5), [], "nothing is nothing")

// --- UIDs are text from the file --------------------------------------------

;["__proto__", "constructor", "toString", "valueOf", "hasOwnProperty"].forEach(function (uid) {
  var events = Ical.parse(cal([
    vevent(["UID:" + uid, "SUMMARY:series", "DTSTART:20261116T090000", "RRULE:FREQ=WEEKLY"]),
    vevent(["UID:" + uid, "SUMMARY:moved", "RECURRENCE-ID:20261123T090000", "DTSTART:20261123T150000"])
  ]))
  var items
  try { items = Calendar.agenda(events, NOW - 6 * 3600000, 7, 10) } catch (e) { items = null }
  t.ok(items !== null, "a UID of " + uid + " does not break the card")
  t.ok(items && items[0].title === "moved", "and its moved occurrence replaces the original")
})
t.eq(({}).push, undefined, "nothing was added to Object.prototype")

process.exit(t.report("calendar-limits"))
