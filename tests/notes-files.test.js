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

t.deep(Notes.parseListing("note-20261201-100000.md\nnote-20261202-100000.md\nbad name?.md\n.x.md\n\n"),
  ["note-20261202-100000.md", "note-20261201-100000.md"], "newest first, bad names left out")
t.deep(Notes.parseListing("a.md\na.md\nb.md"), ["b.md", "a.md"], "each once")
var many = []
for (var i = 0; i < 500; i++) many.push("n" + i + ".md")
t.eq(Notes.parseListing(many.join("\n")).length, Notes.MAX_NOTES, "bounded")
t.deep(Notes.parseListing("toString.md\n__proto__.md\nconstructor.md"),
  ["toString.md", "constructor.md"], "names that are also object keys; _ cannot start one")
t.deep(Notes.parseListing(null), [], "nothing")

t.eq(Notes.title("# Shopping\n- milk"), "Shopping", "a Markdown heading")
t.eq(Notes.title("\n\n  ## Plan  \nmore"), "Plan", "after blank lines")
t.eq(Notes.title("just text"), "just text", "plain")
t.eq(Notes.title(""), "", "empty")

process.exit(t.report("notes-files"))
