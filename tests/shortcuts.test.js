// The shortcuts card: a setting chooses ids from a fixed table and can never
// name a command, a path or an argument.
var fs = require("fs")
var t = require("./harness.js")
var Shortcuts = require("../model/Shortcuts.js")
var Settings = require("../model/Settings.js")

t.deep(Shortcuts.list(undefined), Shortcuts.DEFAULT, "no setting is the default six")
t.deep(Shortcuts.list(["lock", "terminal", "lock"]), ["lock", "terminal"], "order kept, once each")
t.deep(Shortcuts.list("emoji, menu,nope"), ["emoji", "menu"], "a comma-separated string, as the panel writes it")
t.deep(Shortcuts.list([]), [], "an empty list stays empty")
t.deep(Shortcuts.list(Shortcuts.IDS), Shortcuts.IDS.slice(0, Shortcuts.MAX_SHORTCUTS), "at most eight")
;["rm -rf ~", "/usr/bin/sh", "omarchy-launch-terminal", "terminal;reboot", "__proto__", "constructor",
  "toString", "../terminal"].forEach(function (bad) {
  t.deep(Shortcuts.list([bad]), [], "refuses " + JSON.stringify(bad))
  t.deep(Shortcuts.command(bad, "/usr/share/omarchy"), [], "and runs nothing for it")
})
t.deep(Settings.normalize({ shortcuts: ["lock", "$(id)"] }).shortcuts, ["lock"], "Settings reads it the same way")

t.deep(Shortcuts.command("lock", "/usr/share/omarchy"), ["/usr/share/omarchy/bin/omarchy-system-lock"], "a command")
t.deep(Shortcuts.command("lock", "/opt/omarchy/"), ["/opt/omarchy/bin/omarchy-system-lock"], "a trailing slash")
;["", "relative", "/a/../etc", "/tmp/$(id)", "/tmp/a b", "/tmp/a\nb", null].forEach(function (bad) {
  t.eq(Shortcuts.home(bad), "/usr/share/omarchy", "OMARCHY_PATH " + JSON.stringify(bad) + " falls back")
})

t.eq(Shortcuts.toggled(["terminal", "lock"], "lock"), "terminal", "toggling off")
t.eq(Shortcuts.toggled(["terminal"], "emoji"), "terminal,emoji", "toggling on, at the end")
t.eq(Shortcuts.toggled(["terminal"], "nope"), "terminal", "an unknown id changes nothing")
t.eq(Shortcuts.toggled(Shortcuts.IDS.slice(0, 8), "menu").split(",").length, 8, "a ninth is not added")

// Every command in the table names an Omarchy script, with no path and no
// shell in it, and every id has a label and a glyph.
Shortcuts.IDS.forEach(function (id) {
  var a = Shortcuts.action(id)
  t.ok(a && /^omarchy-[a-z-]+$/.test(a.bin), id + " runs an Omarchy script by name")
  t.ok(a.label !== "" && a.glyph !== "", id + " has a label and a glyph")
  var installed = "/usr/share/omarchy/bin/" + a.bin
  if (fs.existsSync("/usr/share/omarchy/bin")) t.ok(fs.existsSync(installed), a.bin + " exists in this Omarchy")
})
t.eq(Object.keys(Shortcuts.ACTIONS).length, Shortcuts.IDS.length, "every action is listed")

process.exit(t.report("shortcuts"))
