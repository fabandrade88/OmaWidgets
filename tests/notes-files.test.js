// The notes folder: which files count as notes, how new ones are named, and
// what the card calls each one.
var t = require("./harness.js")
var Notes = require("../model/Notes.js")

;["note-20261202-143005.md", "Shopping list.md", "ideas_v2.md", "a.md"].forEach(function (ok) {
  t.ok(Notes.isName(ok), "a note: " + ok)
})
;["", ".md", ".hidden.md", "notes.txt", "a..b.md", "../x.md", "a/b.md", "-rf.md", "a\nb.md",
  "x".repeat(90) + ".md", "‮evil.md", "café.md", null, {}, 7].forEach(function (bad) {
  t.ok(!Notes.isName(bad), "not a note: " + JSON.stringify(bad))
})

var d = new Date(2026, 11, 2, 9, 5, 7)
t.eq(Notes.newName(d, []), "note-20261202-090507.md", "named by when it was made")
t.eq(Notes.newName(d, ["note-20261202-090507.md"]), "note-20261202-090507-2.md", "made unique")
t.eq(Notes.newName(d, ["note-20261202-090507.md", "note-20261202-090507-2.md"]),
  "note-20261202-090507-3.md", "and again")
t.ok(Notes.isName(Notes.newName(new Date(NaN), [])), "a bad date still gives a good name")

t.eq(Notes.conflictName("Shopping list.md", []), "Shopping list-conflict.md", "a copy beside the note")
t.eq(Notes.conflictName("a.md", ["a-conflict.md"]), "a-conflict-2.md", "made unique")
t.eq(Notes.conflictName("a-conflict.md", ["a-conflict.md"]), "a-conflict-2.md", "a copy of a copy is not a-conflict-conflict")
t.eq(Notes.conflictName("a-conflict-2.md", ["a-conflict.md"]), "a-conflict-2.md", "and keeps its stem")
t.ok(Notes.isName(Notes.conflictName("x".repeat(80) + ".md", [])), "a long name still gives a good one")
t.ok(Notes.conflictName("x".repeat(80) + ".md", []).length <= 72, "cut to fit")
t.ok(Notes.isName(Notes.conflictName("../evil.md", [])), "a bad name gives a good one")
t.ok(Notes.isName(Notes.conflictName("a.md", null)), "no list is an empty one")
var full = ["a-conflict.md"]
for (var k = 2; k < 1000; k++) full.push("a-conflict-" + k + ".md")
t.ok(full.indexOf(Notes.conflictName("a.md", full)) === -1, "never a name already taken")

function names(list) { return list.map(function (e) { return e.name }) }
var listed = [{ name: "b.md", modified: 5, title: "b" }]
t.deep(names(Notes.withUnwritten(listed, ["new.md", "b.md"], 9)), ["new.md", "b.md"], "unwritten first, each once")
t.eq(Notes.withUnwritten(listed, ["new.md"], 9)[0].modified, 9, "as of now")
t.deep(names(Notes.withUnwritten(listed, ["../x.md", "", null], 9)), ["b.md"], "only good names")
t.deep(names(Notes.withUnwritten(null, null, 9)), [], "nothing is nothing")
t.eq(listed.length, 1, "the listing is not changed in place")
var listing = Notes.parseListing("old.md\t1000\tfirst\nnew.md\t2000\t# Shopping\nbad name?.md\t3000\tx\n.x.md\t1\t\n\n")
t.deep(names(listing), ["new.md", "old.md"], "most recent first, bad names left out")
t.eq(listing[0].title, "Shopping", "titled by the first line, without #")
t.eq(listing[0].modified, 2000000, "seconds become milliseconds")
t.deep(names(Notes.parseListing("a.md\t5\tx\na.md\t9\ty\nb.md\t1\tz")), ["a.md", "b.md"], "each once")
t.eq(Notes.parseListing("a.md\tsoon\tx")[0].modified, 0, "a bad time is no time")
t.eq(Notes.parseListing("a.md\t1\t\u202eevil\u0007 " + "y".repeat(300))[0].title.length, 80, "title cleaned and bounded")
t.eq(Notes.parseListing("a.md\t1\t\u202eevil")[0].title, "evil", "bidi dropped")
t.eq(Notes.parseListing("a.md\t1\tone\ttwo")[0].title, "one two", "a stray tab")
var many = []
for (var i = 0; i < 500; i++) many.push("n" + i + ".md\t" + i + "\tx")
t.eq(Notes.parseListing(many.join("\n")).length, Notes.MAX_NOTES, "bounded")
t.deep(names(Notes.parseListing("toString.md\t2\t\n__proto__.md\t3\t\nconstructor.md\t1\t")),
  ["toString.md", "constructor.md"], "names that are also object keys; _ cannot start one")
t.deep(Notes.parseListing(null), [], "nothing")

var now = new Date(2026, 11, 2, 15, 0).getTime()
t.eq(Notes.when(new Date(2026, 11, 2, 9, 5).getTime(), now), "09:05", "today: the time")
t.eq(Notes.when(new Date(2026, 11, 1, 23, 0).getTime(), now), "Yesterday", "yesterday")
t.eq(Notes.when(new Date(2026, 10, 20).getTime(), now), "20 Nov", "this year")
t.eq(Notes.when(new Date(2025, 0, 3).getTime(), now), "3 Jan 2025", "another year")
t.eq(Notes.when(0, now), "", "unknown")

t.eq(Notes.title("# Shopping\n- milk"), "Shopping", "a Markdown heading")
t.eq(Notes.title("\n\n  ## Plan  \nmore"), "Plan", "after blank lines")
t.eq(Notes.title("just text"), "just text", "plain")
t.eq(Notes.title(""), "", "empty")

process.exit(t.report("notes-files"))
