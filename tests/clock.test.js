// The clock card's model, checked against the system's own `date` where the
// answer depends on tzdata, and the zone helper against names that are not
// zones.
var cp = require("child_process")
var path = require("path")
var t = require("./harness.js")
var WorldClock = require("../model/WorldClock.js")
var Settings = require("../model/Settings.js")

var helper = path.join(__dirname, "..", "scripts", "omawidgets-zones")
function run(args) {
  return cp.spawnSync("bash", ["--", helper].concat(args), { encoding: "utf8" })
}

// --- names ------------------------------------------------------------------

;["Asia/Tokyo", "UTC", "America/Argentina/Buenos_Aires", "Etc/GMT+5"].forEach(function (z) {
  t.ok(WorldClock.isZone(z), z + " is shaped like a zone")
})
;["../etc/passwd", "Asia/../../etc", "/etc/localtime", "Asia/Tokyo;id", "$(id)", "-rf", "", "a/b/c/d",
  "Asia/Tok yo", "Asia/Tokyo\n", 42, null, new Array(60).join("a")].forEach(function (z) {
  t.ok(!WorldClock.isZone(z), JSON.stringify(z) + " is not")
})
t.deep(WorldClock.zones(["Asia/Tokyo", "bad zone", "Asia/Tokyo", "UTC", "Europe/Berlin", "Asia/Dubai", "Asia/Seoul"]),
  ["Asia/Tokyo", "UTC", "Europe/Berlin", "Asia/Dubai"], "zones keeps valid names, once each, at most four")
t.deep(WorldClock.zones("Asia/Tokyo"), [], "a string is not a list of zones")
t.deep(Settings.normalize({ clockZones: ["Asia/Tokyo", "$(reboot)"] }).clockZones, ["Asia/Tokyo"],
  "Settings reads clockZones through the same rule")
t.eq(Settings.normalize({ clockSeconds: "true" }).clockSeconds, true, "clockSeconds is a flag")
t.eq(WorldClock.city("America/Argentina/Buenos_Aires"), "Buenos Aires", "the city is the last part, spaced")

// --- the helper -------------------------------------------------------------

var out = run(["Asia/Tokyo", "UTC", "../../etc/passwd", "Foo/Bar", "-rf", "America/Sao_Paulo"])
t.eq(out.status, 0, "the helper exits 0")
var offsets = WorldClock.parseOffsets(out.stdout, 6)
t.eq(offsets[0], 540, "Tokyo is nine hours east")
t.eq(offsets[1], 0, "UTC is UTC")
t.deep(offsets.slice(2, 5), [null, null, null], "a path, an unknown zone and an option are refused")
t.eq(offsets[5], -180, "Sao Paulo is three hours west")
t.ok(out.stdout.indexOf("passwd") === -1 && out.stdout.indexOf("Foo") === -1, "a refused name is never echoed")
t.eq(run(["a", "b", "c", "d", "e", "f", "g", "h", "i"]).status, 2, "nine zones are refused")
t.eq(run([]).stdout, "", "no zones, no output")
var berlin = WorldClock.parseOffsets(run(["Europe/Berlin"]).stdout, 1)[0]
var expected = cp.spawnSync("date", ["+%z"], { env: { TZ: ":/usr/share/zoneinfo/Europe/Berlin", PATH: "/usr/bin:/bin" },
  encoding: "utf8" }).stdout.trim()
t.eq(berlin, (expected[0] === "-" ? -1 : 1) * (+expected.slice(1, 3) * 60 + +expected.slice(3)),
  "Berlin's offset is what date says, daylight saving included")

// --- parsing hostile output -------------------------------------------------

t.deep(WorldClock.parseOffsets("0\t+0900\n1\tinvalid\n9\t+0100\n0\t+9999\nx\t+0100", 2), [540, null],
  "only well-formed lines for zones that were asked for")
t.deep(WorldClock.parseOffsets(null, 1), [null], "no output, no offsets")

// --- times ------------------------------------------------------------------

var now = Date.UTC(2026, 10, 22, 23, 30, 15)
var tokyo = WorldClock.shifted(now, 540)
t.eq(tokyo.getHours() + ":" + tokyo.getMinutes(), "8:30", "the time in Tokyo")
t.eq(tokyo.getDate(), 23, "on Tokyo's date")
var local = -new Date(now).getTimezoneOffset()
t.eq(WorldClock.difference(now, local), "same time", "here is the same time")
t.eq(WorldClock.difference(now, local + 330), "+5h 30m", "half-hour zones")
t.eq(WorldClock.difference(now, local - 180), "−3h", "behind")
t.eq(WorldClock.dayHint(now, local), "", "today")
t.eq(WorldClock.dayHint(Date.UTC(2026, 10, 22, 12), local + 24 * 60 - 1), "tomorrow", "a day ahead")
t.eq(WorldClock.dayHint(Date.UTC(2026, 10, 22, 12), local - 24 * 60 + 1), "yesterday", "a day behind")
t.eq(WorldClock.time(new Date(2026, 0, 1, 9, 5, 7), "24h", true), "09:05:07", "seconds")
t.eq(WorldClock.time(new Date(2026, 0, 1, 21, 5, 7), "12h", true), "9:05:07 pm", "seconds in 12-hour")
t.eq(WorldClock.longDate(new Date(2026, 10, 22)), "Sunday, 22 November", "the long date")
t.eq(WorldClock.isoWeek(new Date(2026, 10, 22)), 47, "ISO week")
t.eq(WorldClock.isoWeek(new Date(2027, 0, 1)), 53, "1 January 2027 is in week 53 of 2026")
t.eq(WorldClock.isoWeek(new Date(2024, 11, 30)), 1, "30 December 2024 is in week 1 of 2025")
var h = WorldClock.hands(new Date(2026, 0, 1, 15, 30, 0))
t.deep([h.hour, h.minute, h.second], [105, 180, 0], "hand angles at half past three")

process.exit(t.report("clock"))
