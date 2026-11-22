.import "Coerce.js" as Coerce

// The shortcuts card: a row of buttons for the things people reach for, each
// one an Omarchy command.
//
// The list of what a button may run is this table and nothing else. A setting
// chooses which of these ids to show; it never names a command, a path or an
// argument. Every command is an Omarchy script under $OMARCHY_PATH/bin, run
// with the arguments written here.

var MAX_SHORTCUTS = 8

var ACTIONS = {
  terminal: { label: "Terminal", glyph: "󰆍", bin: "omarchy-launch-terminal", args: [] },
  browser: { label: "Browser", glyph: "󰖟", bin: "omarchy-launch-browser", args: [] },
  files: { label: "Files", glyph: "󰉋", bin: "omarchy-launch-nautilus", args: [] },
  editor: { label: "Editor", glyph: "󰨞", bin: "omarchy-launch-editor", args: [] },
  screenshot: { label: "Screenshot", glyph: "󰄄", bin: "omarchy-capture-screenshot", args: [] },
  record: { label: "Record", glyph: "󰑊", bin: "omarchy-capture-screenrecording", args: [] },
  lock: { label: "Lock", glyph: "󰌾", bin: "omarchy-system-lock", args: [] },
  nightlight: { label: "Night light", glyph: "󰖔", bin: "omarchy-toggle-nightlight", args: [] },
  awake: { label: "Stay awake", glyph: "󰅶", bin: "omarchy-toggle-idle", args: [] },
  silence: { label: "Silence", glyph: "󰂛", bin: "omarchy-toggle-notification-silencing", args: [] },
  background: { label: "Background", glyph: "󰋩", bin: "omarchy-theme-bg-next", args: [] },
  theme: { label: "Theme", glyph: "󰏘", bin: "omarchy-theme-switcher", args: [] },
  emoji: { label: "Emoji", glyph: "󰞅", bin: "omarchy-menu-emoji", args: [] },
  keys: { label: "Keybindings", glyph: "󰌌", bin: "omarchy-menu-keybindings", args: [] },
  menu: { label: "Menu", glyph: "󰍜", bin: "omarchy-menu", args: [] }
}

var IDS = ["terminal", "browser", "files", "editor", "screenshot", "record", "lock", "nightlight",
  "awake", "silence", "background", "theme", "emoji", "keys", "menu"]
var DEFAULT = ["terminal", "browser", "files", "screenshot", "lock", "nightlight"]

// The ids to show, in the order given, known ones only, at most eight. A list
// or a comma-separated string, so the settings panel can write it as text.
function list(value) {
  var source = typeof value === "string" ? value.split(",") : value
  var out = Coerce.subset(source, IDS, DEFAULT)
  return out.slice(0, MAX_SHORTCUTS)
}

function action(id) {
  return Object.prototype.hasOwnProperty.call(ACTIONS, id) ? ACTIONS[id] : null
}

// Where Omarchy keeps its scripts: $OMARCHY_PATH when it is a plain absolute
// path, or the packaged location.
function home(env) {
  var p = String(env || "")
  return /^\/[A-Za-z0-9._\/-]*$/.test(p) && ("/" + p + "/").indexOf("/../") === -1 && p.length <= 256
    ? p.replace(/\/+$/, "") : "/usr/share/omarchy"
}

// The argument vector for an id, or [] for one that is not in the table.
function command(id, omarchyPath) {
  var a = action(id)
  return a ? [home(omarchyPath) + "/bin/" + a.bin].concat(a.args) : []
}

// The list with one id switched on or off, as the text the panel writes.
function toggled(current, id) {
  var now = list(current)
  if (IDS.indexOf(id) === -1) return now.join(",")
  var at = now.indexOf(id)
  if (at !== -1) now.splice(at, 1)
  else if (now.length < MAX_SHORTCUTS) now.push(id)
  return now.join(",")
}

if (typeof module !== "undefined") {
  module.exports = {
    MAX_SHORTCUTS: MAX_SHORTCUTS, ACTIONS: ACTIONS, IDS: IDS, DEFAULT: DEFAULT, list: list,
    action: action, home: home, command: command, toggled: toggled
  }
}
