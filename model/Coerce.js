// Turning an untrusted value into the type a setting needs.
//
// Every stored setting is JSON a user or another tool may have edited by hand,
// so each reader here takes anything and returns either a value of the right
// type, inside its bounds, or the fallback it was given. Shared by Settings.js
// and WidgetSettings.js through `.import`; tests/harness.js resolves that under
// node the way QML does.

// Text from a value that may be anything at all. Only strings, numbers and
// booleans become text: `String()` on a hand-edited object whose toString is
// not a function throws, and one throw in a reader takes the whole plugin down.
function scalar(value) {
  var type = typeof value
  return type === "string" ? value : (type === "number" || type === "boolean" ? String(value) : "")
}

// The bidirectional overrides: U+202A-202E and U+2066-2069 reorder the text
// around them, so a calendar invite or a file name could display as something
// other than what it is. Dropped wherever foreign text is accepted.
var BIDI = /[\u202A-\u202E\u2066-\u2069]/g
// And what is there without being seen: directional marks, zero-width
// characters, soft hyphens, C1 controls and Unicode line separators.
var INVISIBLE = /[\u200B-\u200F\u061C\uFEFF\u00AD\u0080-\u009F\u2028\u2029]/g

function bool(value, fallback) {
  if (value === true || value === false) return value
  if (value === "true") return true
  if (value === "false") return false
  return fallback
}

// Number("") is 0, not NaN, so an absent field is caught before the coercion:
// otherwise every missing number clamps to its minimum, not its default.
function toNumber(value) {
  if (typeof value === "number") return isFinite(value) ? value : NaN
  if (value === undefined || value === null) return NaN
  var text = scalar(value).trim()
  if (text === "") return NaN
  return Number(text)
}

function int(value, fallback, min, max) {
  var n = toNumber(value)
  if (!isFinite(n)) return fallback
  return Math.max(min, Math.min(max, Math.round(n)))
}

function real(value, fallback, min, max) {
  var n = toNumber(value)
  if (!isFinite(n)) return fallback
  return Math.max(min, Math.min(max, n))
}

// A list, whatever engine handed it over: an array injected across the QML
// boundary is a sequence that `Array.isArray` calls false, and reading that as
// "no list" once replaced the saved card order with the defaults. Null means it
// is genuinely not a list, which is not the same as an empty one.
function asList(value) {
  if (Array.isArray(value)) return value.slice()
  if (!value || typeof value !== "object") return null
  var length = value.length
  if (typeof length !== "number" || !isFinite(length) || length < 0) return null
  var out = []
  // Bounded: a length this large is a broken value, not a list of settings.
  var count = Math.min(Math.floor(length), 256)
  for (var i = 0; i < count; i++) out.push(value[i])
  return out
}

// One line of text: no control characters, trimmed, and bounded. What reaches a
// screen matcher, a label or a path check, never a shell.
function text(value, max) {
  return scalar(value).replace(BIDI, "").replace(INVISIBLE, "")
    .replace(/[\u0000-\u001F\u007F]/g, "").trim().slice(0, max > 0 ? max : 64)
}

function choice(value, allowed, fallback) {
  var name = scalar(value).trim()
  return allowed.indexOf(name) !== -1 ? name : fallback
}

// The members of `allowed` that a stored list names, in the stored order, once
// each. A list that is not a list is the fallback; an empty one stays empty.
function subset(value, allowed, fallback) {
  var list = asList(value)
  if (list === null) return fallback.slice()
  var out = []
  for (var i = 0; i < list.length; i++) {
    var name = scalar(list[i]).trim()
    if (allowed.indexOf(name) !== -1 && out.indexOf(name) === -1) out.push(name)
  }
  return out
}

// An absolute path, or one under the home directory written with a leading ~.
// Anything else — relative, empty, with a `..` segment, or with characters no
// file of ours needs (accented Latin letters are fine) — is refused, so a
// hand-edited setting cannot walk a reader somewhere it was never meant to look.
// Returns "" for refused.
function path(value) {
  // Refused rather than cleaned: a path with a control character in it is not
  // the path someone meant, and stripping it would name a different one.
  if (typeof value !== "string" || /[\u0000-\u001F\u007F\u202A-\u202E\u2066-\u2069]/.test(value)) return ""
  var p = text(value, 512)
  if (p === "") return ""
  if (p.charAt(0) !== "/" && p.slice(0, 2) !== "~/") return ""
  if (/(^|\/)\.\.(\/|$)/.test(p)) return ""
  if (!/^[~A-Za-z0-9\u00C0-\u024F _.,@+\/-]+$/.test(p)) return ""
  return p.length > 1 ? p.replace(/\/+$/, "") : p
}

if (typeof module !== "undefined") {
  module.exports = {
    scalar: scalar, BIDI: BIDI, bool: bool, toNumber: toNumber, int: int, real: real, asList: asList,
    text: text, choice: choice, subset: subset, path: path
  }
}
