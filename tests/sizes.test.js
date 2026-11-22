// Tile sizes on the grid: what each card offers, how a stored choice is read
// back, and what a resize does to the tiles around it.
var t = require("./harness.js")
var Sizes = require("../model/Sizes.js")
var Grid = require("../model/Grid.js")
var Settings = require("../model/Settings.js")

// --- the table --------------------------------------------------------------

Settings.KNOWN_CARDS.forEach(function (id) {
  t.ok(Sizes.namesFor(id).indexOf("medium") !== -1, id + " offers medium")
  t.deep(Grid.sizeOf(id), Sizes.VARIANTS[id].medium, id + " medium is the grid's own size")
  var names = Sizes.namesFor(id)
  t.ok(names.length >= 2, id + " offers a size besides medium")
  for (var i = 1; i < names.length; i++) {
    var a = Sizes.VARIANTS[id][names[i - 1]], b = Sizes.VARIANTS[id][names[i]]
    t.ok(a.w * a.h < b.w * b.h, id + " " + names[i] + " is bigger than " + names[i - 1])
  }
  t.ok(Sizes.VARIANTS[id].medium.w === Grid.CARD_COLUMNS, id + " medium is one card wide")
})
t.deep(Sizes.namesFor("pods"), ["small", "medium"], "a card without a large size does not offer one")
t.deep(Sizes.namesFor("nonsense"), ["medium"], "an unknown card offers only medium")
t.eq(Sizes.sizeOf("nonsense", {}), null, "an unknown card has no size of its own")

// --- reading a stored choice -----------------------------------------------

t.eq(Sizes.nameOf("system", { system: "large" }), "large", "a stored size is read")
t.eq(Sizes.nameOf("pods", { pods: "large" }), "medium", "a size the card does not offer is medium")
t.eq(Sizes.nameOf("system", { system: { w: 99 } }), "medium", "an object where a name belongs is medium")
t.eq(Sizes.nameOf("system", null), "medium", "no map at all is medium")
t.deep(Sizes.clean({ system: "large", todo: "medium", pods: "large", media: "small", bogus: "large" }),
  { system: "large", media: "small" }, "clean keeps only real, non-default choices")
var hostile = JSON.parse('{"__proto__": {"polluted": "large"}, "constructor": "large", "todo": "small"}')
var cleaned = Sizes.clean(hostile)
t.deep(cleaned, { todo: "small" }, "prototype keys are not cards")
t.ok(Object.getPrototypeOf(cleaned) === Object.prototype && !({}).polluted, "and pollute nothing")
t.deep(Settings.normalize({ sizes: { system: "large", battery: "large" } }).sizes, { system: "large" },
  "Settings.normalize reads sizes through the same rules")
t.deep(Settings.normalize({ sizes: "large" }).sizes, {}, "a string where the map belongs is no sizes")
t.deep(Settings.normalize({}).sizes, {}, "no sizes by default")

// --- stepping through them --------------------------------------------------

t.eq(Sizes.next("system", "small"), "medium", "small steps to medium")
t.eq(Sizes.next("system", "medium"), "large", "medium steps to large")
t.eq(Sizes.next("system", "large"), "small", "large wraps to small")
t.eq(Sizes.next("pods", "medium"), "small", "a two-size card wraps after medium")
t.eq(Sizes.next("nonsense", "medium"), "medium", "an unknown card stays medium")
t.deep(Sizes.withSize({ media: "small" }, "system", "large"), { system: "large", media: "small" },
  "withSize changes one card and keeps the rest")
t.deep(Sizes.withSize({ system: "large" }, "system", "medium"), {}, "medium is stored as nothing")
t.deep(Sizes.sizesFor(["system", "pods", "todo"], { system: "large", todo: "small" }),
  { system: { w: 8, h: 5 }, todo: { w: 2, h: 2 } }, "sizesFor maps only the cards not at medium")

// --- placing and resizing ---------------------------------------------------

var ids = ["system", "media", "battery"]
var placed = Grid.place(ids, {}, 12, 12, "top-left", Sizes.sizesFor(ids, { system: "large" }))
t.deep(placed.system, { col: 0, row: 0, w: 8, h: 5 }, "a large tile is placed at its size")
t.ok(!Grid.overlaps(placed.system, placed.media) && !Grid.overlaps(placed.system, placed.battery),
  "and nothing is placed under it")

var board = Grid.place(["system", "battery"], { system: { col: 0, row: 0 }, battery: { col: 4, row: 0 } },
  12, 12, "top-left")
var grown = Grid.resize(board, "system", { w: 8, h: 5 }, 12, 12)
t.ok(grown.fits, "growing into a neighbour fits when the neighbour can move down")
t.deep(grown.layout.system, { col: 0, row: 0, w: 8, h: 5 }, "the resized tile keeps its corner")
t.deep(grown.layout.battery, { col: 4, row: 5, w: 4, h: 3 }, "the neighbour it now covers is pushed down")

var tight = Grid.place(["system", "battery"], { system: { col: 0, row: 0 }, battery: { col: 4, row: 3 } },
  16, 6, "top-left")
var moved = Grid.resize(tight, "system", { w: 8, h: 5 }, 16, 6)
t.ok(moved.fits, "when a push would leave the board, the tile moves instead")
t.deep(moved.layout.battery, tight.battery, "and nothing else moves")
t.deep(moved.layout.system, { col: 8, row: 0, w: 8, h: 5 }, "and it lands on the first spot free for it")

var full = Grid.place(["system", "battery"], { system: { col: 0, row: 0 }, battery: { col: 4, row: 0 } },
  8, 5, "top-left")
t.ok(!Grid.resize(full, "system", { w: 8, h: 5 }, 8, 5).fits, "with no room anywhere the resize is refused")
t.eq(Grid.resize(full, "nonsense", { w: 2, h: 2 }, 8, 5), null, "a tile not on the board cannot be resized")

var shrunk = Grid.resize(grown.layout, "system", { w: 4, h: 3 }, 12, 12)
t.ok(shrunk.fits, "shrinking always fits")
t.deep(shrunk.layout.battery, grown.layout.battery, "and leaves the others where they are")
var huge = Grid.resize(board, "system", { w: 9999, h: -3 }, 12, 12)
t.ok(huge.layout.system.w <= 64 && huge.layout.system.h === Grid.sizeOf("system").h,
  "a nonsense size is bounded, or falls back to medium")

// Random boards, random resizes: whatever happens, tiles never overlap.
var seed = 7
function rand(n) { seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n }
var clean = true
for (var round = 0; round < 300; round++) {
  var cards = Settings.KNOWN_CARDS.slice(0, 2 + rand(5))
  var chosen = {}
  cards.forEach(function (id) {
    var names = Sizes.namesFor(id)
    chosen[id] = names[rand(names.length)]
  })
  var cols = 8 + rand(16), rows = 8 + rand(16)
  var start = Grid.place(cards, {}, cols, rows, "top-right", Sizes.sizesFor(cards, chosen))
  var id = cards[rand(cards.length)]
  var next = Sizes.withSize(chosen, id, Sizes.next(id, Sizes.nameOf(id, chosen)))
  var result = Grid.resize(start, id, Sizes.sizeOf(id, next), cols, rows)
  if (!result.fits) continue
  for (var i = 0; i < cards.length; i++) {
    for (var j = i + 1; j < cards.length; j++) {
      if (Grid.overlaps(result.layout[cards[i]], result.layout[cards[j]])) clean = false
    }
  }
}
t.ok(clean, "300 random resizes never leave two tiles overlapping")

process.exit(t.report("sizes"))
