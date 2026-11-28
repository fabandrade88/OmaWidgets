// The notes card's text: what may be stored, and what is shown of it.
//
// The note is a plain-text file in the plugin's own state folder. Anything may
// have been written there by hand or by another program, so what is read back
// is cleaned the same way as what is typed: line breaks normalised, control
// characters other than newline and tab removed, and the length bounded, so a
// note can never become the shell's problem.

var MAX_CHARS = 8000
// GuardedFile's cap: a file this size is not a note anyone typed here.
var MAX_FILE = 64 * 1024

function clean(text) {
  return String(text === undefined || text === null ? "" : text)
    .replace(/\r\n?/g, "\n")
    .replace(/[\u0000-\u0008\u000B-\u001F\u007F\u202A-\u202E\u2066-\u2069]/g, "")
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

if (typeof module !== "undefined") {
  module.exports = {
    MAX_CHARS: MAX_CHARS, MAX_FILE: MAX_FILE, clean: clean, lines: lines,
    firstLine: firstLine, append: append
  }
}
