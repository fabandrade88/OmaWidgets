// Where the weather card asks about when no coordinates are typed: the time
// zone's city from tzdata, or a city name looked up with Open-Meteo.
var t = require("./harness.js")
var Place = require("../model/Place.js")
var Weather = require("../model/Weather.js")
var Settings = require("../model/Settings.js")

// --- city names -------------------------------------------------------------

t.eq(Place.cleanName("  São   Paulo "), "São Paulo", "spaces folded, accents kept")
t.eq(Place.cleanName("Saint-Étienne"), "Saint-Étienne", "hyphens")
t.eq(Place.cleanName("L'Aquila"), "L'Aquila", "apostrophes")
t.eq(Place.cleanName("東京"), "東京", "other scripts")
;["", "a", "52.52", "Berlin&x=1", "Berlin?", "a/b", "Berlin#", "%41", "x=y", "Berlin 2",
  "..", "--", "‮Berlin", null, {}, 42, ["Berlin"]].forEach(function (bad) {
  var out = Place.cleanName(bad)
  t.ok(out === "" || out === "Berlin", "refused or cleaned: " + JSON.stringify(bad))
})
t.eq(Place.cleanName("‮Berlin"), "Berlin", "a bidi override is dropped, not kept")
t.eq(Place.cleanName("x".repeat(200)).length, 60, "bounded")

t.deep(Place.query("Porto, pt"), { name: "Porto", country: "PT" }, "a country code")
t.deep(Place.query("Porto"), { name: "Porto", country: "" }, "none")
t.deep(Place.query("Washington, D.C."), { name: "Washington, D.C.", country: "" }, "only two letters count")
t.eq(Place.query("1,2"), null, "numbers are not a name")

var u = Place.geocodeUrl("São Paulo, BR")
t.eq(u, Place.GEOCODE + "?name=S%C3%A3o%20Paulo&count=1&language=en&format=json&countryCode=BR", "encoded")
t.eq(Place.geocodeUrl("a&b"), "", "nothing to ask")

// --- what geocoding answers -------------------------------------------------

var ok = JSON.stringify({ results: [{ name: "Porto", latitude: 41.14961, longitude: -8.61099, country_code: "pt" }] })
t.deep(Place.parseGeocode(ok), { lat: 41.15, lon: -8.61, name: "Porto, PT" }, "the first result")
t.eq(Place.parseGeocode(JSON.stringify({ generationtime_ms: 1 })), null, "nothing found")
t.eq(Place.parseGeocode(JSON.stringify({ results: [] })), null, "empty results")
t.eq(Place.parseGeocode("not json"), null, "garbage")
t.eq(Place.parseGeocode(JSON.stringify({ results: [{ latitude: 95, longitude: 0 }] })), null, "out of range")
t.eq(Place.parseGeocode(JSON.stringify({ results: [{ latitude: "41", longitude: 0 }] })), null, "a string is not a number")
t.eq(Place.parseGeocode("x".repeat(Place.MAX_BODY + 1)), null, "too big")
t.eq(Place.parseGeocode(JSON.stringify({ results: [{ latitude: 1, longitude: 2, name: "‮A\u0007", country_code: "evil" }] })).name,
  "A", "the name is cleaned and a bad country left out")
t.eq(Place.parseGeocode(JSON.stringify({ results: [{ latitude: 1, longitude: 2, name: { x: 1 } }] })).name, "", "an object name")

// --- the time zone's city ---------------------------------------------------

t.deep(Place.fromIso6709("+4723+00832"), { lat: 47.38, lon: 8.53 }, "degrees and minutes")
t.deep(Place.fromIso6709("-3436-05827"), { lat: -34.6, lon: -58.45 }, "south and west")
t.deep(Place.fromIso6709("+404251-0740023"), { lat: 40.71, lon: -74.01 }, "with seconds")
;["", "4723+00832", "+4723+0083", "+9923+00832", "+4723+18132", "+4723+00832x", null].forEach(function (bad) {
  t.eq(Place.fromIso6709(bad), null, "refused: " + JSON.stringify(bad))
})
t.eq(Place.zoneCity("America/Argentina/Buenos_Aires"), "Buenos Aires", "last part, underscores")
t.deep(Place.parseHere("+4723+00832\tEurope/Zurich\n"), { lat: 47.38, lon: 8.53, name: "Zurich" }, "the helper's line")
t.eq(Place.parseHere(""), null, "a zone with no place")
t.eq(Place.parseHere("+4723+00832\t../etc"), null, "a zone not shaped like one")
t.eq(Place.parseHere("+4723+00832"), null, "no zone")

// --- the stored setting -----------------------------------------------------

t.eq(Weather.mode(""), "auto", "empty is automatic")
t.eq(Weather.mode("52.52, 13.41"), "coords", "coordinates")
t.eq(Weather.mode("Lisbon"), "name", "a name")
t.eq(Weather.mode("Lisbon&x=1"), "auto", "a bad one is as if empty")
t.eq(Settings.normalize({ weatherLocation: " Porto ,  PT " }).weatherLocation, "Porto , PT", "a name is kept, tidied")
t.eq(Weather.urlAt({ lat: 47.38, lon: 8.53 }, "metric"), Weather.url("47.38, 8.53", "metric"), "the same URL either way")
t.eq(Weather.urlAt(null, "metric"), "", "nowhere, no URL")
t.eq(Weather.urlAt({ lat: "1", lon: 2 }, "metric"), "", "only numbers")

// --- a name cut inside an emoji ---------------------------------------------

var cut = Settings.normalize({ weatherLocation: "a".repeat(59) + "\ud83d\ude00" }).weatherLocation
t.ok(!/[\ud800-\udfff]/.test(cut.replace(/[\ud800-\udbff][\udc00-\udfff]/g, "")), "no half an emoji is stored")
t.ok(Place.geocodeUrl(cut).indexOf(Place.GEOCODE) === 0, "and it can still be asked about")
t.eq(Place.cleanName("ab\ud83d"), "ab", "a lone high half")
t.eq(Place.cleanName("\ude00ab"), "ab", "a lone low half")
t.eq(Place.cleanName("ab\ud83d\ude00"), "ab\ud83d\ude00", "a whole emoji is kept")
t.eq(Place.cleanName("Ber\u200blin\u200f"), "Berlin", "invisible characters dropped")

process.exit(t.report("place"))
