.import "Coerce.js" as Coerce
.import "WorldClock.js" as WorldClock
.import "Weather.js" as Weather
.import "WidgetSettings.js" as WidgetSettings

// The options a card shows on its back, behind the gear: which cards have
// them, how the typed text becomes a setting, and which settings the desktop is
// allowed to ask for at all.
//
// The desktop cannot write shell.json itself; it asks the bar widget, which
// writes. That request names a key, and only the keys below are honoured, so a
// card can change its own options and nothing else — not `cards`, not the
// position, not the update check.

var CARDS = ["calendar", "clock", "weather", "photos", "shortcuts"]

// Every option of the cards added after the first six, and nothing more.
var KEYS = Object.keys(WidgetSettings.DEFAULTS)

function has(cardId) {
  return CARDS.indexOf(String(cardId)) !== -1
}

function allowed(key) {
  return typeof key === "string" && KEYS.indexOf(key) !== -1
}

// "Asia/Tokyo, America/New_York" from the stored list, and back.
function zonesText(list) {
  return (Array.isArray(list) ? list : []).join(", ")
}

function parseZones(text) {
  return String(text || "").split(/[,\s]+/).filter(function (z) { return z !== "" }).slice(0, 64)
}

// The names in what was typed that could not be zones at all: shown in red,
// so a typo is caught before the helper is ever asked.
function badZones(text) {
  return parseZones(text).filter(function (z) { return !WorldClock.isZone(z) })
}

function zonesOk(text) {
  var names = parseZones(text)
  return badZones(text).length === 0 && names.length <= WorldClock.MAX_ZONES
}

// Empty is fine for a folder: it means the default place.
function pathOk(text) {
  var t = String(text || "").trim()
  return t === "" || Coerce.path(t) !== ""
}

function locationOk(text) {
  var t = String(text || "").trim()
  return t === "" || Weather.cleanLocation(t) !== ""
}

if (typeof module !== "undefined") {
  module.exports = {
    CARDS: CARDS, KEYS: KEYS, has: has, allowed: allowed, zonesText: zonesText,
    parseZones: parseZones, badZones: badZones, zonesOk: zonesOk, pathOk: pathOk,
    locationOk: locationOk
  }
}
