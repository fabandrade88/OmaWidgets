// Minimal assert harness. The model files are plain ES5 with a CommonJS tail, so
// they load into node as the same source the shell runs.
//
// The one thing node cannot read is QML's `.import "Other.js" as Other`, which
// lets one model file use another. Loading this harness first teaches node that
// line, as a require of the same file under the same name, and nothing else.
var fs = require("fs")
var Module = require("module")
var IMPORT = /^\.import "([A-Za-z0-9_]+\.js)" as ([A-Za-z_][A-Za-z0-9_]*)[ \t]*$/mg
var plainJs = Module._extensions[".js"]
Module._extensions[".js"] = function (module, filename) {
  var source = fs.readFileSync(filename, "utf8")
  if (!/^\.import /m.test(source)) return plainJs(module, filename)
  module._compile(source.replace(IMPORT, function (line, file, name) {
    return "var " + name + " = require(" + JSON.stringify("./" + file) + ")"
  }), filename)
}

var failures = []
var passes = 0

function ok(condition, label) {
  if (condition) { passes++; return }
  failures.push(label)
}

function eq(actual, expected, label) {
  var same = actual === expected
    || (typeof actual === "number" && typeof expected === "number"
      && isFinite(actual) && isFinite(expected) && Math.abs(actual - expected) < 1e-9)
  ok(same, label + " (expected " + JSON.stringify(expected) + ", got " + JSON.stringify(actual) + ")")
}

function deep(actual, expected, label) {
  eq(JSON.stringify(actual), JSON.stringify(expected), label)
}

function report(name) {
  if (failures.length === 0) {
    console.log("ok   " + name + " — " + passes + " assertions")
    return 0
  }
  console.log("FAIL " + name + " — " + failures.length + " of " + (passes + failures.length))
  for (var i = 0; i < failures.length; i++) console.log("     " + failures[i])
  return 1
}

module.exports = { ok: ok, eq: eq, deep: deep, report: report }
