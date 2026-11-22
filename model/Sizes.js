// How big each card can be on the tile grid, in cells.
//
// Every card has a medium size, which is the card as the columns draw it. Some
// also have a small one, which is the card's compact tile, and some a large one,
// which gives the card's content more room: a wider graph, a longer list, the
// album cover. A card is never offered a size its content cannot fill.
//
// Pure data and lookups. Grid.js places whatever sizes it is handed, so the two
// stay apart: this file knows cards, that one knows rectangles.

var NAMES = ["small", "medium", "large"]
var DEFAULT = "medium"

var VARIANTS = {
  system: { small: { w: 4, h: 2 }, medium: { w: 4, h: 5 }, large: { w: 8, h: 5 } },
  todo: { small: { w: 2, h: 2 }, medium: { w: 4, h: 6 }, large: { w: 4, h: 9 } },
  media: { small: { w: 2, h: 2 }, medium: { w: 4, h: 2 }, large: { w: 4, h: 5 } },
  pods: { small: { w: 2, h: 2 }, medium: { w: 4, h: 3 } },
  battery: { small: { w: 2, h: 2 }, medium: { w: 4, h: 3 } },
  power: { small: { w: 2, h: 2 }, medium: { w: 4, h: 2 } },
  calendar: { small: { w: 2, h: 2 }, medium: { w: 4, h: 4 }, large: { w: 4, h: 7 } },
  notes: { small: { w: 2, h: 2 }, medium: { w: 4, h: 4 }, large: { w: 4, h: 7 } },
  storage: { small: { w: 2, h: 2 }, medium: { w: 4, h: 4 }, large: { w: 4, h: 6 } },
  clock: { small: { w: 2, h: 2 }, medium: { w: 4, h: 3 }, large: { w: 4, h: 5 } },
  weather: { small: { w: 2, h: 2 }, medium: { w: 4, h: 4 }, large: { w: 4, h: 6 } },
  photos: { small: { w: 2, h: 2 }, medium: { w: 4, h: 4 }, large: { w: 8, h: 6 } },
  shortcuts: { small: { w: 2, h: 2 }, medium: { w: 4, h: 3 }, large: { w: 8, h: 2 } }
}

function own(map, key) {
  return !!map && typeof map === "object" && Object.prototype.hasOwnProperty.call(map, key)
}

// The sizes a card offers, smallest first. A card this file does not know
// offers only medium, which Grid.js sizes from its own table.
function namesFor(id) {
  var key = String(id)
  if (!own(VARIANTS, key)) return [DEFAULT]
  var out = []
  for (var i = 0; i < NAMES.length; i++) if (own(VARIANTS[key], NAMES[i])) out.push(NAMES[i])
  return out
}

// The size a card is set to, or medium when the stored name is not one it
// offers: a hand-edited "large" on a card without one is simply medium.
function nameOf(id, chosen) {
  var key = String(id)
  var name = own(chosen, key) ? String(chosen[key]) : DEFAULT
  return namesFor(key).indexOf(name) !== -1 ? name : DEFAULT
}

function sizeOf(id, chosen) {
  var key = String(id)
  if (!own(VARIANTS, key)) return null
  var size = VARIANTS[key][nameOf(key, chosen)]
  return { w: size.w, h: size.h }
}

// Every card's size in cells, for Grid.place. Cards left at medium are left out,
// so Grid.js's own table stays the one answer for them.
function sizesFor(ids, chosen) {
  var out = {}
  var list = ids && typeof ids.length === "number" ? ids : []
  for (var i = 0; i < Math.min(list.length, 64); i++) {
    var id = String(list[i])
    if (nameOf(id, chosen) !== DEFAULT) out[id] = sizeOf(id, chosen)
  }
  return out
}

// The size after `current`, wrapping round: what a right-click on a tile asks for.
function next(id, current) {
  var names = namesFor(id)
  var at = names.indexOf(String(current))
  return names[(at + 1) % names.length]
}

// The stored map with one card changed. Medium is the default, so it is stored
// as nothing at all, and the map only ever names cards that differ.
function withSize(chosen, id, name) {
  var out = {}
  for (var key in VARIANTS) {
    if (!own(VARIANTS, key)) continue
    var value = id !== null && key === String(id) ? String(name) : nameOf(key, chosen)
    if (value !== DEFAULT && namesFor(key).indexOf(value) !== -1) out[key] = value
  }
  return out
}

// A stored map, read back: only known cards, only sizes they offer, no mediums.
function clean(chosen) {
  return withSize(chosen, null, null)
}

if (typeof module !== "undefined") {
  module.exports = {
    NAMES: NAMES, DEFAULT: DEFAULT, VARIANTS: VARIANTS,
    namesFor: namesFor, nameOf: nameOf, sizeOf: sizeOf, sizesFor: sizesFor,
    next: next, withSize: withSize, clean: clean
  }
}
