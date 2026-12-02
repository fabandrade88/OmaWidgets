// Edited occurrences and skipped dates, as a hostile file could pile them up:
// many series sharing one UID, thousands of dates on one EXDATE line, and
// property lines too long to be real. Work is asserted as sizes, not time:
// node is an order of magnitude faster than the shell's engine.
var t = require("./harness.js")
var Ical = require("../model/Ical.js")
var Calendar = require("../model/Calendar.js")
var Sets = require("../model/CalendarSets.js")

function stamp(d) {
  function p(n) { return (n < 10 ? "0" : "") + n }
  return d.getFullYear() + p(d.getMonth() + 1) + p(d.getDate()) + "T090000"
}
function wrap(body) { return "BEGIN:VCALENDAR\r\n" + body + "END:VCALENDAR\r\n" }

var now = new Date(2026, 11, 2, 8).getTime()

// --- an edited occurrence still replaces the one it names -------------------

var plain = Ical.parse(wrap(
  "BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:Standup\r\nDTSTART:" + stamp(new Date(2026, 11, 1)) + "\r\nRRULE:FREQ=DAILY\r\nEND:VEVENT\r\n" +
  "BEGIN:VEVENT\r\nUID:a\r\nSUMMARY:Standup moved\r\nRECURRENCE-ID:" + stamp(new Date(2026, 11, 3)) +
  "\r\nDTSTART:20261203T150000\r\nEND:VEVENT\r\n"))
var days = Calendar.agenda(plain, now, 3, 50).map(function (e) { return e.title + "@" + new Date(e.start).getDate() })
t.ok(days.indexOf("Standup@3") === -1, "the edited day is taken out of the series")
t.ok(days.indexOf("Standup moved@3") !== -1, "and shown as edited")
t.ok(days.indexOf("Standup@2") !== -1 && days.indexOf("Standup@4") !== -1, "the other days stay")

// --- one UID, thousands of series and overrides -----------------------------

var body = ""
for (var i = 0; i < 2500; i++)
  body += "BEGIN:VEVENT\r\nUID:x\r\nDTSTART:20261101T090000\r\nRRULE:FREQ=DAILY\r\nEND:VEVENT\r\n"
for (var j = 0; j < 2500; j++)
  body += "BEGIN:VEVENT\r\nUID:x\r\nRECURRENCE-ID:" + stamp(new Date(2026, 10, 1 + (j % 60))) +
    "\r\nDTSTART:19900101T090000\r\nEND:VEVENT\r\n"
var many = Ical.parse(wrap(body))
var moved = Sets.overrides(many, now - Sets.YEAR, now + 31 * 86400000)
t.ok(moved["u:x"].count <= Sets.MAX_OVERRIDES, "overrides per UID are capped")
var old = Ical.parse(wrap("BEGIN:VEVENT\r\nUID:y\r\nRECURRENCE-ID:19900101T090000\r\nDTSTART:19900101T090000\r\nEND:VEVENT\r\n"))
t.ok(!Sets.overrides(old, now - Sets.YEAR, now + 86400000)["u:y"], "an override far from the window is not kept")
t.ok(Sets.overrides(Ical.parse(wrap("BEGIN:VEVENT\r\nUID:__proto__\r\nRECURRENCE-ID:" + stamp(new Date(2026, 11, 3)) +
  "\r\nDTSTART:20261203T090000\r\nEND:VEVENT\r\n")), now - Sets.YEAR, now + 9e8)["u:__proto__"].count === 1, "a __proto__ UID")
t.eq(Calendar.agenda(many, now, 31, 200).length, 200, "the file still gives an agenda")

// --- thousands of dates on one EXDATE line ----------------------------------

var dates = []
for (var k = 0; k < 1900; k++) dates.push(stamp(new Date(2027, 0, 1 + k % 3000)))
var ex = Ical.parse(wrap("BEGIN:VEVENT\r\nUID:e\r\nDTSTART:20261201T090000\r\nRRULE:FREQ=DAILY\r\nEXDATE:" +
  dates.join(",") + "\r\nEXDATE:" + stamp(new Date(2026, 11, 3)) + "\r\nEND:VEVENT\r\n"))
t.eq(ex[0].exdates.length, 500, "the EXDATE ceiling counts dates, not lines")
var huge = []
for (var h = 0; h < 20000; h++) huge.push(stamp(new Date(2027, 0, 1 + h % 3000)))
t.eq(Ical.parse(wrap("BEGIN:VEVENT\r\nUID:h\r\nDTSTART:20261201T090000\r\nEXDATE:" + huge.join(",") +
  "\r\nEND:VEVENT\r\n"))[0].exdates.length, 0, "an EXDATE line longer than 500 dates could need is skipped")
var window = Sets.timeSet(ex[0].exdates, new Date(2027, 0, 1).getTime(), new Date(2027, 0, 11).getTime())
t.eq(Object.keys(window).length, 10, "a skip set holds only dates in the window")

var flood = ""
for (var f = 0; f < 60; f++) flood += "BEGIN:VEVENT\r\nUID:f" + f + "\r\nDTSTART:20261201T090000\r\nEXDATE:" + dates.slice(0, 500).join(",") + "\r\nEND:VEVENT\r\n"
var kept = Ical.parse(wrap(flood)).reduce(function (n, e) { return n + e.exdates.length }, 0)
t.eq(kept, 10000, "skipped dates are capped across the whole read too")

// --- property lines too long to be real -------------------------------------

var params = []
for (var m = 0; m < 30000; m++) params.push("k" + m + "=v")
var long = Ical.parse(wrap("BEGIN:VEVENT\r\nUID:l\r\nX-JUNK;" + params.join(";") + ":x\r\nSUMMARY:kept\r\n" +
  "DTSTART;" + params.slice(0, 40).join(";") + ";TZID=Europe/Lisbon:20261203T090000\r\nEND:VEVENT\r\n"))
t.eq(long.length, 1, "a long unknown line is skipped, not the event")
t.eq(long[0].title, "kept", "and the rest of the event is read")
t.ok(long[0].start > 0, "a time with too many parameters is still a time")

process.exit(t.report("calendar-overrides"))
