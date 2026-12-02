// The options on a card's back: which cards have them, how typed text is read,
// and the one rule that matters most — the desktop can ask for a card's own
// options and nothing else.
var t = require("./harness.js")
var CardOptions = require("../model/CardOptions.js")
var WidgetSettings = require("../model/WidgetSettings.js")
var Settings = require("../model/Settings.js")

;["calendar", "clock", "weather", "photos", "shortcuts"].forEach(function (id) {
  t.ok(CardOptions.has(id), id + " has options")
})
;["system", "todo", "notes", "storage", "", null, "__proto__"].forEach(function (id) {
  t.ok(!CardOptions.has(id), JSON.stringify(id) + " has no options behind a gear")
})

Object.keys(WidgetSettings.DEFAULTS).forEach(function (key) {
  t.ok(CardOptions.allowed(key), key + " may be asked for from the desktop")
})
;["cards", "desktop", "position", "tiles", "sizes", "updateCheck", "opacity", "__proto__",
  "constructor", "toString", "", null, 42, {}].forEach(function (key) {
  t.ok(!CardOptions.allowed(key), JSON.stringify(key) + " may not be")
})
CardOptions.CARDS.forEach(function (id) {
  t.ok(Settings.KNOWN_CARDS.indexOf(id) !== -1, id + " is a known card")
})

t.eq(CardOptions.zonesText(["Asia/Tokyo", "America/New_York"]), "Asia/Tokyo, America/New_York", "zones as text")
t.eq(CardOptions.zonesText("Asia/Tokyo"), "", "a string is not a list of zones")
t.deep(CardOptions.parseZones(" Asia/Tokyo,America/New_York  Europe/Lisbon "),
  ["Asia/Tokyo", "America/New_York", "Europe/Lisbon"], "commas or spaces separate zones")
t.deep(CardOptions.parseZones(""), [], "nothing typed is no zones")
t.ok(CardOptions.zonesOk("Asia/Tokyo, Europe/Lisbon"), "good zones are accepted")
t.ok(CardOptions.zonesOk(""), "no zones is accepted")
t.ok(!CardOptions.zonesOk("a/b, c/d, e/f, g/h, i/j"), "more than four is refused")
t.deep(CardOptions.badZones("Asia/Tokyo, $(id), ../etc"), ["$(id)", "../etc"], "the bad names are named")
t.ok(!CardOptions.zonesOk("Asia/Tokyo;reboot"), "a command is not a zone")
t.deep(Settings.normalize({ clockZones: CardOptions.parseZones("Asia/Tokyo, Europe/Lisbon") }).clockZones,
  ["Asia/Tokyo", "Europe/Lisbon"], "what the field sends is what the setting keeps")

t.ok(CardOptions.pathOk(""), "an empty folder means the default")
t.ok(CardOptions.pathOk("~/Pictures/Férias"), "a home folder with accents")
t.ok(!CardOptions.pathOk("Pictures"), "a relative folder is refused")
t.ok(!CardOptions.pathOk("~/../.ssh"), "climbing out is refused")
t.ok(!CardOptions.pathOk("/tmp/$(id)"), "a command is refused")

t.ok(CardOptions.locationOk("52.52, 13.41"), "a latitude and longitude")
t.ok(CardOptions.locationOk(""), "no location is allowed")
t.ok(CardOptions.locationOk("Berlin"), "a city name is a location")
t.ok(!CardOptions.locationOk("Berlin&x=1"), "but not one that could shape a query")
t.ok(!CardOptions.locationOk("95, 13"), "out of range is refused")

process.exit(t.report("options"))
