// The cards added after the first six: their settings, read from hostile
// values, and the promises that come with adding them — off on a fresh install,
// known to every table that lists cards, and the manifest's defaults agreeing
// with the code's.
var fs = require("fs")
var path = require("path")
var t = require("./harness.js")
var Coerce = require("../model/Coerce.js")
var Settings = require("../model/Settings.js")
var Layout = require("../model/Layout.js")
var Sizes = require("../model/Sizes.js")
var Notes = require("../model/Notes.js")

var manifest = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "manifest.json"), "utf8"))
var defaults = manifest.barWidget.defaults
var added = Settings.KNOWN_CARDS.filter(function (id) { return Settings.FIRST_CARDS.indexOf(id) === -1 })

// --- adding a card ----------------------------------------------------------

t.deep(Settings.DEFAULTS.cards, Settings.FIRST_CARDS, "a fresh install shows only the first six")
t.deep(defaults.cards, Settings.FIRST_CARDS, "and so does the manifest")
t.deep(Settings.normalize({}).cards, Settings.FIRST_CARDS, "an empty entry is the first six")
t.ok(added.length > 0, "there are cards added since")
added.forEach(function (id) {
  t.ok(Layout.cardName(id) !== "", id + " has a name for the popup")
  t.ok(Layout.tileLabel(id) !== "", id + " has a tile label")
  t.ok(Sizes.namesFor(id).length >= 2, id + " has sizes on the grid")
  t.deep(Settings.normalize({ cards: [id] }).cards, [id], id + " can be switched on")
  t.ok(manifest.barWidget.schema.some(function (s) { return s.key === "cards" && s.description.indexOf(id) !== -1 }),
    id + " is named in the manifest's description of cards")
})
for (var key in Settings.DEFAULTS) {
  t.ok(Object.prototype.hasOwnProperty.call(defaults, key), "the manifest has a default for " + key)
  t.deep(defaults[key], Settings.DEFAULTS[key], "the manifest's " + key + " matches the code's")
}
for (var mkey in defaults) {
  t.ok(Object.prototype.hasOwnProperty.call(Settings.DEFAULTS, mkey), "the code knows the manifest's " + mkey)
}

// --- paths ------------------------------------------------------------------

t.eq(Coerce.path("/home/me/cal"), "/home/me/cal", "an absolute path is kept")
t.eq(Coerce.path("~/Calendários/Trabalho"), "~/Calendários/Trabalho", "a ~/ path with accents is kept")
t.eq(Coerce.path("/home/me/cal/"), "/home/me/cal", "a trailing slash is dropped")
t.eq(Coerce.path("/"), "/", "the root stays the root")
;["relative/cal", "../etc", "/home/me/../../etc", "/a/..", "~user/cal", "", null, undefined, 42, {},
  "/tmp/$(id)", "/tmp/`id`", "/tmp/a;b", "/tmp/a|b", "/tmp/a\nb", "/tmp/a\"b", "/tmp/*", "/tmp/a&b",
  "-rf", "~/../.ssh"].forEach(function (bad) {
  t.eq(Coerce.path(bad), "", "path refuses " + JSON.stringify(bad))
})
t.eq(Coerce.path("/" + new Array(600).join("a")).length, 512, "a path is bounded")

// --- the calendar's settings ------------------------------------------------

var cal = Settings.normalize({ calendarPath: "~/.calendars", calendarDays: "14" })
t.eq(cal.calendarPath, "~/.calendars", "calendarPath is read")
t.eq(cal.calendarDays, 14, "calendarDays is read from a string")
t.eq(Settings.normalize({ calendarDays: 999 }).calendarDays, 31, "calendarDays is at most 31")
t.eq(Settings.normalize({ calendarDays: -2 }).calendarDays, 1, "and at least 1")
t.eq(Settings.normalize({ calendarPath: "/tmp/$(reboot)" }).calendarPath, "", "a hostile folder is refused")

// --- lists ------------------------------------------------------------------

t.deep(Coerce.subset(["b", "x", "a", "b"], ["a", "b"], ["a"]), ["b", "a"], "subset keeps order, once each")
t.deep(Coerce.subset("a", ["a"], ["a"]), ["a"], "a string is not a list, so the fallback")
t.deep(Coerce.subset([], ["a"], ["a"]), [], "an empty list stays empty")
t.deep(Coerce.subset({ length: 1e9, 0: "a" }, ["a"], []), ["a"], "a huge length is bounded")
t.eq(Coerce.text("a\u0000b\u001bc", 64), "abc", "text drops control characters")

// --- notes ------------------------------------------------------------------

t.eq(Notes.clean("a\r\nb\rc"), "a\nb\nc", "line endings become newlines")
t.eq(Notes.clean("tab\there\u0000\u001b[31m\u007f"), "tab\there[31m", "control characters go, tabs stay")
t.eq(Notes.clean(null), "", "nothing is an empty note")
t.eq(Notes.clean(new Array(50000).join("x")).length, Notes.MAX_CHARS, "a note is bounded")
t.deep(Notes.lines("  one \n\n two\n   \n"), ["one", "two"], "lines skips the blank ones")
t.eq(Notes.firstLine("\n\n  milk  \neggs"), "milk", "the first line with something on it")
t.eq(Notes.firstLine(""), "", "an empty note has no first line")
t.eq(Notes.append("milk\n\n", "eggs"), "milk\neggs", "append adds a line after the last one")
t.eq(Notes.append("", "eggs"), "eggs", "append to an empty note")
t.eq(Notes.append("milk", "  "), "milk", "a blank addition changes nothing")
t.eq(Notes.append("milk", "a\nb"), "milk\na b", "an addition is one line")
t.eq(Notes.append(new Array(Notes.MAX_CHARS + 10).join("x"), "more").length, Notes.MAX_CHARS, "and the result is still bounded")

process.exit(t.report("widgets"))
