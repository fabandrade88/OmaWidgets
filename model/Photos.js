// The photo frame: which pictures a folder holds, and which one comes next.
//
// The list comes from scripts/omawidgets-photos, one path a line. It is read
// again here: a line is kept only if it is a path under the folder that was
// asked about, with no `..` and no control character in it.

var MAX_PHOTOS = 2000
var MAX_BYTES = 16 * 1024 * 1024

// "~/Pictures" with the home folder put in; "" when there is no home to use.
function expand(path, home) {
  var p = String(path || "")
  if (p === "") p = "~/Pictures"
  if (p.indexOf("~/") === 0 || p === "~") return home ? home + p.slice(1) : ""
  return p
}

function parseList(text, folder) {
  var out = []
  var root = String(folder || "")
  if (root === "" || root.charAt(0) !== "/") return out
  var prefix = root === "/" ? "/" : root + "/"
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length && out.length < MAX_PHOTOS; i++) {
    var line = lines[i]
    if (line.indexOf(prefix) !== 0 || line.length > 1024) continue
    if (/[\u0000-\u001F\u007F]/.test(line) || ("/" + line + "/").indexOf("/../") !== -1) continue
    out.push(line)
  }
  return out
}

// A shuffled order of `count` indices, from `random` (Math.random by default),
// so every picture is shown once before any is shown twice.
function shuffle(count, random) {
  var rand = typeof random === "function" ? random : Math.random
  var order = []
  for (var i = 0; i < count; i++) order.push(i)
  for (var j = order.length - 1; j > 0; j--) {
    var k = Math.floor(rand() * (j + 1))
    var tmp = order[j]; order[j] = order[k]; order[k] = tmp
  }
  return order
}

// "beach.jpg" from its path, for the caption.
function name(path) {
  var parts = String(path || "").split("/")
  // A file name is anyone's text: shown without the characters that reorder it.
  return parts[parts.length - 1].replace(/[\u0000-\u001F\u007F\u202A-\u202E\u2066-\u2069\u200B-\u200F\u061C\uFEFF\u00AD\u0080-\u009F\u2028\u2029]/g, "")
}

if (typeof module !== "undefined") {
  module.exports = {
    MAX_PHOTOS: MAX_PHOTOS, MAX_BYTES: MAX_BYTES, expand: expand, parseList: parseList,
    shuffle: shuffle, name: name
  }
}
