.import "Coerce.js" as Coerce
.import "Sizes.js" as Sizes
.import "WidgetSettings.js" as WidgetSettings

// Settings normalisation.
//
// The stored object is untrusted: JSON a user or another tool edited by hand in
// ~/.config/omarchy/shell.json. A string where a number belongs, a negative
// width, an unknown card id or a position that does not exist must each produce
// a working widget rather than a broken binding, so every field is coerced and
// clamped and anything unrecognised falls back to its default.
var CARD_SYSTEM = "system", CARD_PODS = "pods", CARD_BATTERY = "battery"
var CARD_POWER = "power", CARD_MEDIA = "media", CARD_TODO = "todo"
var CARD_CALENDAR = "calendar", CARD_NOTES = "notes", CARD_STORAGE = "storage"
var CARD_CLOCK = "clock", CARD_WEATHER = "weather", CARD_PHOTOS = "photos"
var CARD_SHORTCUTS = "shortcuts"

// The six cards a fresh install shows. The ones added since are off until
// switched on, so an update never puts something new on anyone's desktop.
var FIRST_CARDS = [CARD_SYSTEM, CARD_MEDIA, CARD_TODO, CARD_PODS, CARD_BATTERY, CARD_POWER]

// Also the canonical order: a card toggled off and back on returns to its
// place here rather than to the end of the list.
var KNOWN_CARDS = FIRST_CARDS.concat([CARD_CALENDAR, CARD_NOTES, CARD_STORAGE, CARD_CLOCK, CARD_WEATHER, CARD_PHOTOS, CARD_SHORTCUTS])

// Kept in step with Layout.POSITIONS by tests/input.test.js. Duplicated rather
// than imported because a QML `.import` would stop `node` loading this file.
var POSITIONS = ["top-left", "top-center", "top-right", "middle-left", "middle-right",
  "bottom-left", "bottom-center", "bottom-right"]

var DEFAULTS = {
  desktop: true,
  position: "top-right",
  marginX: 28, marginY: 20,
  cardWidth: 268,
  spacing: 10,
  columns: 1,
  opacity: 0.92,
  compact: false,
  // The full cards on a board of cells instead of in columns. Off by default;
  // `tiles` holds each card's cell, and a card without one takes a free spot.
  grid: false,
  tiles: {},
  // A card's size on the grid, by name; one left out is medium. See Sizes.js.
  sizes: {},
  intervalMs: 2000,
  cards: FIRST_CARDS.slice(),
  monitor: "",
  hidePodsWhenAbsent: true, hideMediaWhenIdle: true,
  showCoreBars: true,
  // Compact mode's own geometry. A tile is square, so one number sizes it.
  tileSize: 132,
  // Independent of Style.cornerRadius on purpose: a theme with square corners
  // still wants its small tiles rounded, which is compact mode's whole idea.
  tileRadius: 18,
  albumArt: true,
  preferredPlayer: "",
  // The Pomodoro cycle. 25/5/15 is a convention, not a law.
  focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15, longBreakEvery: 4,
  todoRows: 5,
  // A phase that ends waits for you: chaining rounds without asking is how a
  // break you did not take still counts down.
  autoAdvance: false,
  // One GET of the published manifest a day, to say whether a newer version
  // exists. Nothing is installed by it — see UpdateService.
  updateCheck: true,
  // Day-first and 24-hour, which is what most of the world writes.
  dateFormat: "dd-MM-yyyy", timeFormat: "24h"
}

// Card order is the user's, the set is ours: unknown ids drop and duplicates
// collapse, so a hand-edited list cannot render a card twice or invent one.
function cardList(raw) {
  var value = Coerce.asList(raw)
  if (value === null) return DEFAULTS.cards.slice()
  var out = []
  for (var i = 0; i < value.length; i++) {
    var id = Coerce.scalar(value[i]).trim()
    if (KNOWN_CARDS.indexOf(id) !== -1 && out.indexOf(id) === -1) out.push(id)
  }
  return out
}

// Each card's cell on the tile grid. Only known cards are read, so a key such as
// __proto__ is never touched, and every cell is bounded and whole.
function tileCells(raw) {
  var out = {}
  for (var i = 0; raw && typeof raw === "object" && i < KNOWN_CARDS.length; i++) {
    var cell = raw[KNOWN_CARDS[i]] || {}
    var col = Coerce.int(cell.col, -1, 0, 255), row = Coerce.int(cell.row, -1, 0, 255)
    if (col >= 0 && row >= 0) out[KNOWN_CARDS[i]] = { col: col, row: row }
  }
  return out
}

// A monitor name reaches Quickshell's screen matcher, never a shell, so the only
// thing to enforce is a sane length and no control characters.
function monitorName(value) { return Coerce.text(value, 64) }

// Kept in step with DateTime.js by tests/datetime.test.js.
var DATE_FORMATS = ["dd-MM-yyyy", "dd/MM/yyyy", "yyyy-MM-dd", "MM/dd/yyyy"]
var TIME_FORMATS = ["24h", "12h"]

for (var widgetKey in WidgetSettings.DEFAULTS) DEFAULTS[widgetKey] = WidgetSettings.DEFAULTS[widgetKey]

function normalize(raw) {
  var source = raw && typeof raw === "object" ? raw : {}
  var position = Coerce.scalar(source.position).trim()
  var compact = Coerce.bool(source.compact, DEFAULTS.compact)
  return WidgetSettings.read(source, {
    desktop: Coerce.bool(source.desktop, DEFAULTS.desktop),
    position: POSITIONS.indexOf(position) !== -1 ? position : DEFAULTS.position,
    marginX: Coerce.int(source.marginX, DEFAULTS.marginX, 0, 400),
    marginY: Coerce.int(source.marginY, DEFAULTS.marginY, 0, 400),
    cardWidth: Coerce.int(source.cardWidth, DEFAULTS.cardWidth, 180, 520),
    spacing: Coerce.int(source.spacing, DEFAULTS.spacing, 0, 48),
    // Compact tiles are small, so a single column wastes the space a full card
    // needs. The default follows the mode rather than the other way round.
    columns: Coerce.int(source.columns, compact ? 2 : DEFAULTS.columns, 1, 6),
    opacity: Coerce.real(source.opacity, DEFAULTS.opacity, 0.2, 1),
    compact: compact,
    grid: Coerce.bool(source.grid, DEFAULTS.grid),
    tiles: tileCells(source.tiles),
    sizes: Sizes.clean(source.sizes),
    // The floor is 500ms deliberately: every sample is a few small virtual-file
    // reads, but 10ms should not turn a widget into a busy loop in the shell.
    intervalMs: Coerce.int(source.intervalMs, DEFAULTS.intervalMs, 500, 60000),
    cards: cardList(source.cards),
    monitor: monitorName(source.monitor),
    hidePodsWhenAbsent: Coerce.bool(source.hidePodsWhenAbsent, DEFAULTS.hidePodsWhenAbsent),
    hideMediaWhenIdle: Coerce.bool(source.hideMediaWhenIdle, DEFAULTS.hideMediaWhenIdle),
    showCoreBars: Coerce.bool(source.showCoreBars, DEFAULTS.showCoreBars),
    tileSize: Coerce.int(source.tileSize, DEFAULTS.tileSize, 88, 260),
    tileRadius: Coerce.int(source.tileRadius, DEFAULTS.tileRadius, 0, 64),
    albumArt: Coerce.bool(source.albumArt, DEFAULTS.albumArt),
    // Matched against the player's identity, D-Bus name or desktop entry, and
    // never used as anything but a substring comparison.
    preferredPlayer: monitorName(source.preferredPlayer),
    focusMinutes: Coerce.int(source.focusMinutes, DEFAULTS.focusMinutes, 1, 180),
    shortBreakMinutes: Coerce.int(source.shortBreakMinutes, DEFAULTS.shortBreakMinutes, 1, 60),
    longBreakMinutes: Coerce.int(source.longBreakMinutes, DEFAULTS.longBreakMinutes, 1, 120),
    longBreakEvery: Coerce.int(source.longBreakEvery, DEFAULTS.longBreakEvery, 1, 12),
    todoRows: Coerce.int(source.todoRows, DEFAULTS.todoRows, 1, 20),
    autoAdvance: Coerce.bool(source.autoAdvance, DEFAULTS.autoAdvance),
    updateCheck: Coerce.bool(source.updateCheck, DEFAULTS.updateCheck),
    // Duplicated from DateTime.js for the same reason POSITIONS is.
    dateFormat: Coerce.choice(source.dateFormat, DATE_FORMATS, DEFAULTS.dateFormat),
    timeFormat: Coerce.choice(source.timeFormat, TIME_FORMATS, DEFAULTS.timeFormat)
  })
}

if (typeof module !== "undefined") {
  module.exports = {
    CARD_SYSTEM: CARD_SYSTEM, CARD_PODS: CARD_PODS,
    CARD_BATTERY: CARD_BATTERY, CARD_POWER: CARD_POWER, CARD_MEDIA: CARD_MEDIA,
    CARD_TODO: CARD_TODO, CARD_CALENDAR: CARD_CALENDAR, CARD_NOTES: CARD_NOTES, CARD_STORAGE: CARD_STORAGE, CARD_CLOCK: CARD_CLOCK, CARD_WEATHER: CARD_WEATHER, CARD_PHOTOS: CARD_PHOTOS, CARD_SHORTCUTS: CARD_SHORTCUTS, FIRST_CARDS: FIRST_CARDS,
    KNOWN_CARDS: KNOWN_CARDS, POSITIONS: POSITIONS,
    DATE_FORMATS: DATE_FORMATS, TIME_FORMATS: TIME_FORMATS,
    DEFAULTS: DEFAULTS, asList: Coerce.asList, normalize: normalize, cardList: cardList,
    tileCells: tileCells
  }
}
