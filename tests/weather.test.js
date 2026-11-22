// The weather card's model: the one URL it may fetch, and Open-Meteo's answer
// as a hostile or broken server could send it.
var t = require("./harness.js")
var Weather = require("../model/Weather.js")
var Settings = require("../model/Settings.js")

// --- where to ask -----------------------------------------------------------

t.deep(Weather.location("52.5201, 13.4049"), { lat: 52.52, lon: 13.4 }, "rounded to two decimals")
t.deep(Weather.location("-23.55;-46.63"), { lat: -23.55, lon: -46.63 }, "south and west, semicolon")
t.deep(Weather.location("40.7 -74"), { lat: 40.7, lon: -74 }, "a space between them")
;["", "91,0", "0,181", "abc", "52.5", "52.5,13.4,9", "52.5,13.4&x=1", "1e2,3", "52.5,13.4\n", null, {}, 52.5,
  "0x10,5", " , "].forEach(function (bad) {
  t.eq(Weather.location(bad), null, "refuses " + JSON.stringify(bad))
})
t.eq(Weather.cleanLocation(" 52.5201 , 13.4049 "), "52.52,13.4", "stored in one form")
t.eq(Settings.normalize({ weatherLocation: "52.52,13.41&evil=1" }).weatherLocation, "", "Settings refuses a bad one")
t.eq(Settings.normalize({}).weatherLocation, "", "no location by default")
t.eq(Settings.normalize({ weatherUnits: "kelvin" }).weatherUnits, "metric", "units are metric or imperial")
t.eq(Settings.normalize({ weatherPlace: "Berlin\u001b[31m" }).weatherPlace, "Berlin[31m", "the place name is plain text")

var u = Weather.url("52.52,13.41", "imperial")
t.ok(u.indexOf("https://api.open-meteo.com/v1/forecast?latitude=52.52&longitude=13.41&") === 0, "the one host")
t.ok(/temperature_unit=fahrenheit&wind_speed_unit=mph$/.test(u), "imperial units")
t.ok(Weather.url("52.52,13.41", "metric").indexOf("fahrenheit") === -1, "metric is the default")
t.eq(Weather.url("", "metric"), "", "no location, no URL")
t.ok(/^https:\/\/[A-Za-z0-9._~:\/?#@!&*+,;=%-]+$/.test(u), "the URL passes the fetch helper's pattern")

// --- the answer -------------------------------------------------------------

var GOOD = JSON.stringify({
  current: { temperature_2m: 3.7, apparent_temperature: -0.0, weather_code: 61, is_day: 0,
    wind_speed_10m: 10.4, relative_humidity_2m: 75 },
  daily: { time: ["2026-11-22", "2026-11-23", "bad", "2026-11-25"], weather_code: [80, 77, 3, 3],
    temperature_2m_max: [5.6, 3.3, 2, "hot"], temperature_2m_min: [2.2, 0.1, 1, -1],
    precipitation_probability_max: [88, 33, 0, 0] }
})
var r = Weather.parse(GOOD)
t.eq(r.current.temperature, 3.7, "temperature")
t.eq(r.current.code, 61, "weather code")
t.eq(r.current.day, false, "night")
t.eq(r.days.length, 2, "a day with a bad date or reading is dropped")
t.eq(r.days[0].rain, 88, "chance of rain")
t.eq(Weather.parse("not json"), null, "not JSON")
t.eq(Weather.parse("{}"), null, "no current reading")
t.eq(Weather.parse(JSON.stringify({ current: { temperature_2m: "warm" } })), null, "a temperature that is not a number")
t.eq(Weather.parse(JSON.stringify({ current: { temperature_2m: 1e9 } })), null, "or not a temperature")
t.eq(Weather.parse(new Array(Weather.MAX_BODY + 10).join(" ")), null, "an oversized body")
t.eq(Weather.parse(null), null, "nothing")
var odd = Weather.parse(JSON.stringify({ current: { temperature_2m: 20, weather_code: 9999, wind_speed_10m: -5,
  relative_humidity_2m: 400 }, daily: { time: new Array(100).fill("2026-01-01"), temperature_2m_max: new Array(100).fill(1),
  temperature_2m_min: new Array(100).fill(0) } }))
t.eq(odd.current.code, -1, "an unknown code")
t.eq(odd.current.wind, null, "a negative wind is unknown")
t.eq(odd.current.humidity, null, "humidity over 100 is unknown")
t.eq(odd.days.length, 7, "at most a week of days")
var proto = Weather.parse('{"current":{"temperature_2m":1},"__proto__":{"polluted":1}}')
t.ok(({}).polluted === undefined && proto !== null, "a __proto__ key pollutes nothing")

// --- saying it --------------------------------------------------------------

t.eq(Weather.describe(0), "Clear", "clear")
t.eq(Weather.describe(63), "Rain", "rain")
t.eq(Weather.describe(95), "Thunderstorm", "storm")
t.eq(Weather.describe(-1), "Unknown", "unknown")
t.ok(Weather.glyph(0, false) !== Weather.glyph(0, true), "clear at night is the moon")
t.eq(Weather.degrees(-0.4), "0°", "degrees round")
t.eq(Weather.degrees(null), "—", "an unknown temperature")
t.eq(Weather.wind(12.6, "imperial"), "13 mph", "wind in mph")
t.eq(Weather.dayName("2026-11-24", 2), "Tue", "a day's name")
t.eq(Weather.dayName("2026-11-22", 0), "Today", "today")

process.exit(t.report("weather"))
