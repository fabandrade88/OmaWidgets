// The calendar card's model: reading .ics text, expanding repeats, and the
// labels it shows. Times are built in local time, as the card reads them.
var t = require("./harness.js")
var Ical = require("../model/Ical.js")
var Calendar = require("../model/Calendar.js")

function local(y, mo, d, h, mi) { return new Date(y, mo - 1, d, h || 0, mi || 0).getTime() }
function vevent(lines) { return "BEGIN:VEVENT\r\n" + lines.join("\r\n") + "\r\nEND:VEVENT\r\n" }
function cal(events) { return "BEGIN:VCALENDAR\r\nVERSION:2.0\r\n" + events.join("") + "END:VCALENDAR\r\n" }

// --- reading -----------------------------------------------------------------

var one = Ical.parse(cal([vevent(["UID:a", "SUMMARY:Stand-up\\, team", "DTSTART:20261123T093000",
  "DTEND:20261123T094500", "LOCATION:Room 2"])]))
t.eq(one.length, 1, "one event")
t.eq(one[0].title, "Stand-up, team", "escaped commas are unescaped")
t.eq(one[0].start, local(2026, 11, 23, 9, 30), "a floating time is local")
t.eq(one[0].end - one[0].start, 15 * 60000, "the end is read")
t.eq(one[0].location, "Room 2", "the location is read")

var folded = Ical.parse(cal([vevent(["SUMMARY:A very long", "  title folded", "DTSTART;VALUE=DATE:20261124"])]))
t.eq(folded[0].title, "A very long title folded", "a folded line is joined")
t.ok(folded[0].allDay, "a DATE start is all day")
t.eq(folded[0].end - folded[0].start, 86400000, "an all-day event without an end lasts its day")

var utc = Ical.parse(cal([vevent(["DTSTART:20261123T120000Z", "DURATION:PT1H30M"])]))
t.eq(utc[0].start, Date.UTC(2026, 10, 23, 12), "a Z time is UTC")
t.eq(utc[0].end - utc[0].start, 90 * 60000, "DURATION gives the end")
t.eq(utc[0].title, "(no title)", "an event without a summary still shows")

var tz = Ical.parse(cal([vevent(["DTSTART;TZID=\"Europe/Berlin\":20261123T080000"])]))
t.eq(tz[0].start, local(2026, 11, 23, 8), "a TZID time is read as local time")

var skipped = Ical.parse(cal([
  vevent(["SUMMARY:cancelled", "STATUS:CANCELLED", "DTSTART:20261123T080000"]),
  vevent(["SUMMARY:no start"]),
  vevent(["SUMMARY:bad date", "DTSTART:20261399T250000"]),
  vevent(["SUMMARY:kept", "DTSTART:20261123T080000",
    "BEGIN:VALARM", "SUMMARY:alarm text", "DTSTART:20200101T000000", "END:VALARM"])
]))
t.eq(skipped.length, 1, "cancelled, startless and impossible events are dropped")
t.eq(skipped[0].title, "kept", "an alarm's summary does not replace the event's")
t.eq(skipped[0].start, local(2026, 11, 23, 8), "nor does its start")

// --- hostile text ------------------------------------------------------------

t.deep(Ical.parse(""), [], "empty text is no events")
t.deep(Ical.parse(null), [], "null is no events")
t.deep(Ical.parse("garbage\n:::\n;;;=\nBEGIN:VEVENT"), [], "an unterminated event is not an event")
var control = Ical.parse(cal([vevent(["SUMMARY:bell\u0007 and \u001b[31mred", "DTSTART:20261123T080000"])]))
t.ok(!/[\u0000-\u001F]/.test(control[0].title), "control characters are removed from text")
var long = Ical.parse(cal([vevent(["SUMMARY:" + new Array(5000).join("x"), "DTSTART:20261123T080000"])]))
t.ok(long[0].title.length <= 200, "a title is bounded")
var many = []
for (var i = 0; i < 6000; i++) many.push(vevent(["DTSTART:20261123T090000"]))
t.eq(Ical.parse(cal(many)).length, Ical.MAX_EVENTS, "the number of events read is bounded")
t.eq(Ical.ruleValue("FREQ=SECONDLY"), null, "an unsupported frequency is no rule")
t.eq(Ical.ruleValue("FREQ=DAILY;INTERVAL=0").interval, 1, "a zero interval is one")
t.eq(Ical.ruleValue("FREQ=DAILY;COUNT=999999999").count, 5000, "a huge count is bounded")
t.eq(Ical.durationValue("-PT1H"), 0, "a negative duration is none")
t.eq(Ical.durationValue("P9999W"), 366 * 86400000, "a huge duration is bounded")

// --- repeats -----------------------------------------------------------------

var now = local(2026, 11, 23, 8, 0) // a Monday
function agendaOf(lines, days) { return Calendar.agenda(Ical.parse(cal([vevent(lines)])), now, days || 7, 40) }

var daily = agendaOf(["SUMMARY:Pills", "DTSTART:20100101T090000", "RRULE:FREQ=DAILY"])
t.eq(daily.length, 7, "a daily event since 2010 shows once a day for a week")
t.eq(daily[0].start, local(2026, 11, 23, 9), "starting today")

var weekly = agendaOf(["DTSTART:20261102T100000", "RRULE:FREQ=WEEKLY;BYDAY=MO,WE,FR"], 7)
t.deep(weekly.map(function (e) { return new Date(e.start).getDay() }), [1, 3, 5], "BYDAY picks the weekdays")

var counted = agendaOf(["DTSTART:20261120T100000", "RRULE:FREQ=DAILY;COUNT=5"], 14)
t.eq(counted.length, 2, "COUNT counts from the first occurrence, not from today")

var until = agendaOf(["DTSTART:20261120T100000", "RRULE:FREQ=DAILY;UNTIL=20261125T235959Z"], 14)
t.eq(until.length, 3, "UNTIL ends the series")

var monthly = Calendar.agenda(Ical.parse(cal([vevent(["DTSTART:20260131T100000", "RRULE:FREQ=MONTHLY"])])),
  local(2026, 2, 1), 90, 40)
t.deep(monthly.map(function (e) { return new Date(e.start).getMonth() + 1 }), [3],
  "a monthly event on the 31st skips the months without one")

var yearly = Calendar.agenda(Ical.parse(cal([vevent(["DTSTART;VALUE=DATE:19960229", "RRULE:FREQ=YEARLY"])])),
  local(2027, 1, 1), 365 * 2, 40)
t.eq(yearly.length, 1, "a 29 February birthday shows only in a leap year")
t.eq(Ical.timeValue("19900229", {}), null, "29 February in a year without one is refused")

var excluded = agendaOf(["UID:x", "DTSTART:20261123T090000", "RRULE:FREQ=DAILY;COUNT=3",
  "EXDATE:20261124T090000"])
t.eq(excluded.length, 2, "EXDATE takes an occurrence out")

var edited = Calendar.agenda(Ical.parse(cal([
  vevent(["UID:s", "SUMMARY:Sync", "DTSTART:20261123T090000", "RRULE:FREQ=DAILY;COUNT=3"]),
  vevent(["UID:s", "SUMMARY:Sync (moved)", "RECURRENCE-ID:20261124T090000", "DTSTART:20261124T150000"])
])), now, 7, 40)
t.deep(edited.map(function (e) { return e.title }), ["Sync", "Sync (moved)", "Sync"],
  "an edited occurrence replaces the one it names")
t.eq(edited[1].start, local(2026, 11, 24, 15), "at its new time")

var dst = Calendar.agenda(Ical.parse(cal([vevent(["DTSTART:20260301T090000", "RRULE:FREQ=WEEKLY"])])),
  local(2026, 3, 20), 30, 40)
t.ok(dst.every(function (e) { return new Date(e.start).getHours() === 9 }),
  "a weekly 9:00 stays at 9:00 across a daylight saving change")

var ongoing = agendaOf(["SUMMARY:Workshop", "DTSTART:20261123T070000", "DTEND:20261123T110000"])
t.eq(ongoing.length, 1, "an event under way is on the agenda")
var past = agendaOf(["DTSTART:20261123T060000", "DTEND:20261123T070000"])
t.eq(past.length, 0, "one that has ended is not")

var forever = Ical.parse(cal([vevent(["DTSTART:19000101T000000", "RRULE:FREQ=DAILY;INTERVAL=1"])]))
var started = Date.now()
var lots = Calendar.agenda(forever, now, 31, 200)
t.ok(Date.now() - started < 500, "every day since 1900 is still quick")
t.eq(lots.length, 30, "and gives one a day, the midnight already past excluded")
var monthsAgo = Ical.parse(cal([vevent(["DTSTART:19000101T000000", "RRULE:FREQ=MONTHLY"])]))
t.eq(Calendar.agenda(monthsAgo, now, 7, 40).length, 0, "a monthly rule too old for the step bound shows nothing")

t.eq(Calendar.agenda(Ical.parse(cal(many)), now, 7, 500).length, 200, "the agenda is bounded")

// --- labels ------------------------------------------------------------------

t.eq(Calendar.dayLabel(local(2026, 11, 23, 20), now, "dd-MM-yyyy"), "Today", "today")
t.eq(Calendar.dayLabel(local(2026, 11, 24, 1), now, "dd-MM-yyyy"), "Tomorrow", "tomorrow")
t.eq(Calendar.dayLabel(local(2026, 11, 26), now, "dd-MM-yyyy"), "Thursday", "a weekday this week")
t.eq(Calendar.dayLabel(local(2026, 12, 7), now, "yyyy-MM-dd"), "2026-12-07", "the date beyond that")
t.eq(Calendar.shortDayLabel(local(2026, 11, 24, 9), now, "dd-MM-yyyy"), "Tmrw", "short tomorrow")
t.eq(Calendar.shortDayLabel(local(2026, 11, 26), now, "dd-MM-yyyy"), "Thu", "short weekday")
t.eq(Calendar.shortDayLabel(local(2026, 12, 7), now, "dd-MM-yyyy"), "7/12", "short date, day first")
t.eq(Calendar.shortDayLabel(local(2026, 12, 7), now, "MM/dd/yyyy"), "12/7", "short date, month first")
t.eq(Calendar.timeLabel({ allDay: true }, "24h"), "All day", "all day")
t.eq(Calendar.timeLabel({ start: local(2026, 11, 23, 14, 5), allDay: false }, "12h"), "2:05 pm", "12-hour")
t.eq(Calendar.countdown({ start: now + 25 * 60000, allDay: false }, now), "in 25 min", "minutes")
t.eq(Calendar.countdown({ start: now + 150 * 60000, allDay: false }, now), "in 2 h 30 min", "hours")
t.eq(Calendar.countdown({ start: now - 1, allDay: false }, now), "now", "under way")
t.eq(Calendar.countdown({ start: now + 3 * 86400000, allDay: false }, now), "", "beyond a day")
var items = [{ allDay: true, start: now - 1, end: now + 9e7 }, { allDay: false, start: now + 1, end: now + 2 }]
t.eq(Calendar.upNext(items, now), items[1], "up next prefers the next timed event")
t.eq(Calendar.upNext([], now), null, "nothing coming up is null")

process.exit(t.report("calendar"))
