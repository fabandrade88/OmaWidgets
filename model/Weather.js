.import "Place.js" as Place

// The weather card: where to ask, what Open-Meteo answered, and how to say it.
//
// Open-Meteo needs no key and no account. What leaves the machine is the
// latitude and longitude the user typed, rounded to two decimals (about a
// kilometre), and the units. With no location typed, the place comes from the
// system's time zone (Place.js); it is never guessed from the IP address.

var HOST = "https://api.open-meteo.com/v1/forecast"
var MAX_BODY = 32 * 1024
var MAX_DAYS = 7
var UNITS = ["metric", "imperial"]

// "52.52, 13.41" as { lat, lon } rounded to two decimals, or null.
function location(text) {
  var m = /^[ \t]*(-?\d{1,2}(?:\.\d{1,8})?)[ \t]*[,; \t][ \t]*(-?\d{1,3}(?:\.\d{1,8})?)[ \t]*$/.exec(typeof text === "string" ? text : "")
  if (!m) return null
  var lat = Math.round(+m[1] * 100) / 100, lon = Math.round(+m[2] * 100) / 100
  if (!(lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180)) return null
  return { lat: lat, lon: lon }
}

// The stored form of a location: "52.52,13.41", a city name, or "" for
// automatic (and for anything that is neither).
function cleanLocation(text) {
  var at = location(text)
  return at ? at.lat + "," + at.lon : Place.cleanName(text)
}

// What a stored location asks for: "auto", "coords" or "name".
function mode(text) {
  var t = cleanLocation(text)
  return t === "" ? "auto" : location(t) ? "coords" : "name"
}

// The forecast URL for typed coordinates; see urlAt for the others.
function url(text, units) {
  return urlAt(location(text), units)
}

// The one forecast URL this card ever fetches. Every part is a number or a
// constant.
function urlAt(at, units) {
  if (!at || typeof at.lat !== "number" || typeof at.lon !== "number") return ""
  var imperial = units === "imperial"
  return HOST + "?latitude=" + at.lat + "&longitude=" + at.lon
    + "&current=temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m,relative_humidity_2m"
    + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
    + "&timezone=auto&forecast_days=" + MAX_DAYS
    + (imperial ? "&temperature_unit=fahrenheit&wind_speed_unit=mph" : "")
}

function number(value, min, max) {
  return typeof value === "number" && isFinite(value) && value >= min && value <= max ? value : null
}

function code(value) {
  var n = number(value, 0, 99)
  return n === null ? -1 : Math.round(n)
}

// Open-Meteo's answer as { current, days }, or null if it is not one. Every
// field is checked for type and range; a day missing a reading is dropped.
function parse(body) {
  var data
  if (typeof body !== "string" || body.length > MAX_BODY) return null
  try { data = JSON.parse(body) } catch (e) { return null }
  if (!data || typeof data !== "object" || !data.current || typeof data.current !== "object") return null
  var c = data.current
  var current = {
    temperature: number(c.temperature_2m, -150, 150),
    feelsLike: number(c.apparent_temperature, -150, 150),
    code: code(c.weather_code),
    day: c.is_day !== 0,
    wind: number(c.wind_speed_10m, 0, 500),
    humidity: number(c.relative_humidity_2m, 0, 100)
  }
  if (current.temperature === null) return null
  var days = []
  var d = data.daily && typeof data.daily === "object" ? data.daily : {}
  var times = Array.isArray(d.time) ? d.time : []
  for (var i = 0; i < times.length && i < MAX_DAYS; i++) {
    var date = typeof times[i] === "string" && /^\d{4}-\d{2}-\d{2}$/.test(times[i]) ? times[i] : ""
    var high = number((d.temperature_2m_max || [])[i], -150, 150)
    var low = number((d.temperature_2m_min || [])[i], -150, 150)
    if (date === "" || high === null || low === null) continue
    days.push({ date: date, code: code((d.weather_code || [])[i]), high: high, low: low,
      rain: number((d.precipitation_probability_max || [])[i], 0, 100) })
  }
  return { current: current, days: days }
}

// WMO weather interpretation codes, as Open-Meteo documents them.
function describe(c) {
  if (c === 0) return "Clear"
  if (c === 1) return "Mostly clear"
  if (c === 2) return "Partly cloudy"
  if (c === 3) return "Overcast"
  if (c === 45 || c === 48) return "Fog"
  if (c >= 51 && c <= 57) return "Drizzle"
  if (c === 66 || c === 67) return "Freezing rain"
  if (c >= 61 && c <= 65) return c === 65 ? "Heavy rain" : "Rain"
  if (c >= 71 && c <= 77) return "Snow"
  if (c >= 80 && c <= 82) return "Showers"
  if (c === 85 || c === 86) return "Snow showers"
  if (c >= 95) return "Thunderstorm"
  return "Unknown"
}

var SUN = "󰖙", MOON = "󰖔", PARTLY = "󰖕", CLOUD = "󰖐", FOG = "󰖑"
var RAIN = "󰖗", POUR = "󰖖", SNOW = "󰖘", STORM = "󰖓", SLEET = "󰙿"

function glyph(c, day) {
  if (c === 0 || c === 1) return day === false ? MOON : SUN
  if (c === 2) return PARTLY
  if (c === 3) return CLOUD
  if (c === 45 || c === 48) return FOG
  if (c === 56 || c === 57 || c === 66 || c === 67) return SLEET
  if (c === 65 || c === 82) return POUR
  if ((c >= 51 && c <= 63) || c === 80 || c === 81) return RAIN
  if ((c >= 71 && c <= 77) || c === 85 || c === 86) return SNOW
  if (c >= 95) return STORM
  return CLOUD
}

function degrees(value) {
  return value === null || value === undefined ? "—" : Math.round(value) + "°"
}

function wind(value, units) {
  return value === null ? "—" : Math.round(value) + (units === "imperial" ? " mph" : " km/h")
}

// "Today", "Tue": the forecast's own dates are local to the place.
function dayName(date, index) {
  if (index === 0) return "Today"
  var p = String(date).split("-")
  var d = new Date(+p[0], +p[1] - 1, +p[2])
  return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.getDay()]
}

if (typeof module !== "undefined") {
  module.exports = {
    MAX_BODY: MAX_BODY, UNITS: UNITS, location: location, cleanLocation: cleanLocation, mode: mode,
    url: url, urlAt: urlAt,
    parse: parse, describe: describe, glyph: glyph, degrees: degrees, wind: wind, dayName: dayName
  }
}
