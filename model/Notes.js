// The notes card's text: what may be stored, and what is shown of it.
//
// Each note is a Markdown file in the plugin's own notes folder,
// $XDG_STATE_HOME/omawidgets/notes/, one file per note. Anything may
// have been written there by hand or by another program, so what is read back
// is cleaned the same way as what is typed: line breaks normalised, control
// characters other than newline and tab removed, and the length bounded, so a
// note can never become the shell's problem.

var MAX_CHARS = 20000
// GuardedFile's cap: a file this size is not a note anyone typed here.
var MAX_FILE = 64 * 1024

function clean(text) {
  return String(text === undefined || text === null ? "" : text)
    .replace(/\r\n?/g, "\n")
    .replace(/[\u0000-\u0008\u000B-\u001F\u007F\u202A-\u202E\u2066-\u2069\u200B-\u200F\u061C\uFEFF\u00AD\u0080-\u009F\u2028\u2029]/g, "")
    .slice(0, MAX_CHARS)
}

// Every line with something on it, trimmed: what the tile and IPC show.
function lines(text) {
  return clean(text).split("\n").map(function (line) { return line.trim() })
    .filter(function (line) { return line !== "" })
}

function firstLine(text) {
  var all = lines(text)
  return all.length > 0 ? all[0] : ""
}

// The note with one more line on the end, for a keybind that jots something
// down without opening anything. A blank addition changes nothing.
function append(text, addition) {
  var line = clean(addition).replace(/\n/g, " ").trim()
  if (line === "") return clean(text)
  var body = clean(text).replace(/\n+$/, "")
  return clean(body === "" ? line : body + "\n" + line)
}

// How many notes the card keeps track of, and which file names count as one:
// a .md file whose name is plain letters, digits, spaces, dots, dashes and
// underscores. Anything else in the folder is left alone and not shown.
var MAX_NOTES = 100
var NAME = /^[A-Za-z0-9][A-Za-z0-9 ._-]{0,80}\.md$/

function isName(name) {
  return typeof name === "string" && NAME.test(name) && name.indexOf("..") === -1
}

function pad(n) {
  return (n < 10 ? "0" : "") + n
}

// A new note's file: note-20261202-143005.md, made unique against `taken`.
function newName(date, taken) {
  var d = date instanceof Date && !isNaN(date.getTime()) ? date : new Date()
  var base = "note-" + d.getFullYear() + pad(d.getMonth() + 1) + pad(d.getDate())
    + "-" + pad(d.getHours()) + pad(d.getMinutes()) + pad(d.getSeconds())
  var list = Array.isArray(taken) ? taken : []
  var name = base + ".md"
  for (var i = 2; list.indexOf(name) !== -1 && i < 1000; i++) name = base + "-" + i + ".md"
  return name
}

// Where a note's words go when its file changed elsewhere since it was read:
// "<name>-conflict.md" beside it, made unique against `taken`, so both
// versions stay to be merged by hand.
function conflictName(name, taken) {
  var stem = isName(name) ? name.slice(0, -3).replace(/-conflict(-\d+)?$/, "") : "note"
  var base = stem.slice(0, 60) + "-conflict"
  var list = Array.isArray(taken) ? taken : []
  var out = base + ".md"
  for (var i = 2; list.indexOf(out) !== -1 && i < 1000; i++) out = base + "-" + i + ".md"
  return isName(out) && list.indexOf(out) === -1 ? out : newName(new Date(), list)
}

// The helper's listing as the notes to show: one "<name>\t<seconds>\t<first
// line>" per line, kept only with a valid name, each name once, most recently
// changed first, and bounded. Each entry is { name, modified, title }.
function parseListing(text) {
  var seen = {}, out = []
  String(text || "").split("\n").forEach(function (line) {
    var parts = line.split("\t")
    var name = parts[0]
    if (!isName(name) || seen["n:" + name]) return
    seen["n:" + name] = true
    var stamp = /^\d{1,12}$/.test(parts[1] || "") ? +parts[1] * 1000 : 0
    out.push({ name: name, modified: stamp, title: title(parts.slice(2).join(" ")).slice(0, 80) })
  })
  return out.sort(function (a, b) { return b.modified - a.modified }).slice(0, MAX_NOTES)
}

// A listing with the notes that have no file yet put first, each name once:
// a new note still open, or one whose save failed, is not dropped from view.
function withUnwritten(found, unwritten, now) {
  var out = Array.isArray(found) ? found.slice() : []
  var have = out.map(function (e) { return e.name })
  ;(Array.isArray(unwritten) ? unwritten : []).forEach(function (n) {
    if (isName(n) && have.indexOf(n) === -1) { have.push(n); out.unshift({ name: n, modified: now, title: "" }) }
  })
  return out
}

// When a note was last changed, briefly: "14:30" today, "Yesterday", "2 Dec".
function when(ms, now) {
  if (!(ms > 0)) return ""
  var d = new Date(ms), n = new Date(now > 0 ? now : Date.now())
  var day = new Date(n.getFullYear(), n.getMonth(), n.getDate()).getTime()
  if (ms >= day) return pad(d.getHours()) + ":" + pad(d.getMinutes())
  if (ms >= day - 86400000) return "Yesterday"
  return d.getDate() + " " + ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.getMonth()]
    + (d.getFullYear() !== n.getFullYear() ? " " + d.getFullYear() : "")
}

// What a note is called on the card: its first line, without Markdown's #.
function title(text) {
  return firstLine(text).replace(/^#+\s*/, "")
}

if (typeof module !== "undefined") {
  module.exports = {
    MAX_CHARS: MAX_CHARS, MAX_FILE: MAX_FILE, clean: clean, lines: lines,
    firstLine: firstLine, append: append, MAX_NOTES: MAX_NOTES, isName: isName,
    newName: newName, conflictName: conflictName, parseListing: parseListing, withUnwritten: withUnwritten, title: title, when: when
  }
}
