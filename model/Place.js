.import "Coerce.js" as Coerce

// Where the weather card asks about, when the user has not typed coordinates.
//
// Three ways, picked by what `weatherLocation` holds:
//   ""            automatic: the city that names the system's time zone, read
//                 from tzdata's zone1970.tab on this machine. Nothing is asked
//                 of anyone to find it, and the IP address is never used.
//   "52.52,13.41" coordinates, as before (Weather.location).
//   "Lisbon"      a city name, looked up once with Open-Meteo's geocoding,
//                 the same service the forecast comes from. "Porto, PT" keeps
//                 the search to one country.

var GEOCODE = "https://geocoding-api.open-meteo.com/v1/search"
var MAX_BODY = 16 * 1024
var MAX_NAME = 60

// Letters, spaces and the punctuation place names use. No digits, so a name
// can never be mistaken for coordinates, and none of & = ? # / %, so nothing
// typed here could shape the query even before it is encoded.
var NAME = /^[^\x00-\x1f\x7f0-9!"#$%&*+\/:;<=>?@\[\\\]^_`{|}~]+$/
// A letter: ASCII ones, or anything past ASCII (accents, other scripts).
var LETTER = /[A-Za-z]|[^\x00-\x7f]/

// Cutting to length can split an emoji in two, and half of one is not text
// encodeURIComponent will take: the stray half is dropped.
function wholeCharacters(text) {
  var out = ""
  for (var i = 0; i < text.length; i++) {
    var c = text.charCodeAt(i)
    if (c >= 0xD800 && c <= 0xDBFF) {
      var next = text.charCodeAt(i + 1)
      if (next >= 0xDC00 && next <= 0xDFFF) { out += text.charAt(i) + text.charAt(i + 1); i++ }
    } else if (c < 0xDC00 || c > 0xDFFF) {
      out += text.charAt(i)
    }
  }
  return out
}

function cleanName(text) {
  var t = wholeCharacters(Coerce.text(typeof text === "string" ? text : "", MAX_NAME))
    .replace(/\s+/g, " ").trim()
  return t.length >= 2 && NAME.test(t) && LETTER.test(t) ? t : ""
}

// { name, country } from "Porto, PT"; the country only when it is two letters.
function query(text) {
  var t = cleanName(text)
  if (t === "") return null
  var m = /^(.*\S)\s*,\s*([A-Za-z]{2})$/.exec(t)
  return m ? { name: m[1], country: m[2].toUpperCase() } : { name: t, country: "" }
}

function geocodeUrl(text) {
  var q = query(text)
  if (!q) return ""
  try { encodeURIComponent(q.name) } catch (e) { return "" }
  return GEOCODE + "?name=" + encodeURIComponent(q.name) + "&count=1&language=en&format=json"
    + (q.country !== "" ? "&countryCode=" + q.country : "")
}

function coordinate(value, limit) {
  return typeof value === "number" && isFinite(value) && Math.abs(value) <= limit
    ? Math.round(value * 100) / 100 : null
}

// The first place Open-Meteo found, as { lat, lon, name }, or null when it
// found none or answered with something else.
function parseGeocode(body) {
  var data
  if (typeof body !== "string" || body.length > MAX_BODY) return null
  try { data = JSON.parse(body) } catch (e) { return null }
  var first = data && Array.isArray(data.results) ? data.results[0] : null
  if (!first || typeof first !== "object") return null
  var lat = coordinate(first.latitude, 90), lon = coordinate(first.longitude, 180)
  if (lat === null || lon === null) return null
  var name = Coerce.text(typeof first.name === "string" ? first.name : "", 40)
  var country = typeof first.country_code === "string" && /^[A-Za-z]{2}$/.test(first.country_code)
    ? first.country_code.toUpperCase() : ""
  return { lat: lat, lon: lon, name: name + (name !== "" && country !== "" ? ", " + country : "") }
}

// ISO 6709 as tzdata writes it: +-DDMM+-DDDMM, or with seconds +-DDMMSS+-DDDMMSS.
function fromIso6709(text) {
  var m = /^([+-])(\d{2})(\d{2})(\d{2})?([+-])(\d{3})(\d{2})(\d{2})?$/.exec(typeof text === "string" ? text : "")
  if (!m) return null
  function part(sign, d, mi, s) {
    return (sign === "-" ? -1 : 1) * (+d + +mi / 60 + (s ? +s / 3600 : 0))
  }
  var lat = coordinate(part(m[1], m[2], m[3], m[4]), 90)
  var lon = coordinate(part(m[5], m[6], m[7], m[8]), 180)
  return lat === null || lon === null ? null : { lat: lat, lon: lon }
}

// "America/Argentina/Buenos_Aires" -> "Buenos Aires".
function zoneCity(zone) {
  var parts = String(zone || "").split("/")
  return Coerce.text(parts[parts.length - 1].replace(/_/g, " "), 40)
}

// One line from `omawidgets-zones --here`: "<coordinates>\t<zone>".
function parseHere(text) {
  var line = String(text || "").split("\n")[0].split("\t")
  if (line.length !== 2 || !/^[A-Za-z][A-Za-z0-9_+-]*(\/[A-Za-z0-9_+-]+){0,2}$/.test(line[1])) return null
  var at = fromIso6709(line[0])
  if (!at) return null
  at.name = zoneCity(line[1])
  return at
}

if (typeof module !== "undefined") {
  module.exports = {
    GEOCODE: GEOCODE, MAX_BODY: MAX_BODY, cleanName: cleanName, query: query,
    geocodeUrl: geocodeUrl, parseGeocode: parseGeocode, fromIso6709: fromIso6709,
    zoneCity: zoneCity, parseHere: parseHere
  }
}
