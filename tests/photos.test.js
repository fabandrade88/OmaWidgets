// The photo frame: the folder's list as the helper prints it, read again here,
// and the helper itself against folders and names built to mislead it.
var cp = require("child_process")
var fs = require("fs")
var os = require("os")
var path = require("path")
var t = require("./harness.js")
var Photos = require("../model/Photos.js")
var Settings = require("../model/Settings.js")

// --- the model --------------------------------------------------------------

t.eq(Photos.expand("", "/home/me"), "/home/me/Pictures", "empty is ~/Pictures")
t.eq(Photos.expand("~/Fotos", "/home/me"), "/home/me/Fotos", "~/ is the home folder")
t.eq(Photos.expand("~/Fotos", ""), "", "no home, no folder")
t.eq(Photos.expand("/srv/pics", "/home/me"), "/srv/pics", "an absolute folder is kept")
var list = Photos.parseList([
  "/pics/a.jpg", "/pics/sub/b.png", "/other/c.jpg", "/pics/../etc/d.png", "/pics/e\u001bf.jpg",
  "relative.jpg", "", "/picsx/g.jpg", "/pics/" + new Array(1100).join("x") + ".jpg"
].join("\n"), "/pics")
t.deep(list, ["/pics/a.jpg", "/pics/sub/b.png"], "only paths under the folder, with no .. or control characters")
t.deep(Photos.parseList("/a.jpg", "relative"), [], "a relative folder lists nothing")
var many = []
for (var i = 0; i < 3000; i++) many.push("/p/" + i + ".jpg")
t.eq(Photos.parseList(many.join("\n"), "/p").length, Photos.MAX_PHOTOS, "the list is bounded")
var seq = [0.1, 0.9, 0.5, 0.3], n = 0
var order = Photos.shuffle(5, function () { return seq[n++ % seq.length] })
t.deep(order.slice().sort(), [0, 1, 2, 3, 4], "a shuffle shows every picture once")
t.deep(Photos.shuffle(0), [], "nothing to shuffle")
t.eq(Photos.name("/pics/sub/beach day.jpg"), "beach day.jpg", "the caption is the file name")
t.eq(Settings.normalize({ photosPath: "/tmp/$(id)" }).photosPath, "", "a hostile folder is refused")
t.eq(Settings.normalize({ photosMinutes: 0 }).photosMinutes, 1, "at least a minute a picture")
t.eq(Settings.normalize({ photosMinutes: "5000" }).photosMinutes, 1440, "at most a day")

// --- the helper -------------------------------------------------------------

var helper = path.join(__dirname, "..", "scripts", "omawidgets-photos")
function run(args) { return cp.spawnSync("bash", ["--", helper].concat(args), { encoding: "utf8", timeout: 20000 }) }
var dir = fs.mkdtempSync(path.join(os.tmpdir(), "omaw-photos-"))
var png = Buffer.from("89504E470D0A1A0A", "hex")
function put(rel) { fs.mkdirSync(path.dirname(path.join(dir, rel)), { recursive: true }); fs.writeFileSync(path.join(dir, rel), png) }
put("a.jpg"); put("sub/B.PNG"); put("sub/two/c.webp"); put("sub/two/three/too-deep.jpg")
put(".hidden.jpg"); put(".cache/x.jpg"); put("notes.txt"); put("evil\nname.jpg"); put("tab\tname.png")
fs.symlinkSync("/usr/share", path.join(dir, "link"))
cp.spawnSync("mkfifo", [path.join(dir, "fifo.jpg")])
var out = run([dir])
var seen = out.stdout.split("\n").filter(Boolean).map(function (p) { return path.relative(dir, p) }).sort()
t.eq(out.status, 0, "the helper exits 0")
t.deep(seen, ["a.jpg", "sub/B.PNG", "sub/two/c.webp"],
  "pictures three levels deep; not hidden, deeper, not pictures, control characters, symlinks or FIFOs")
t.eq(run([dir + "/../x"]).status, 2, "a .. in the folder is refused")
t.eq(run(["relative"]).status, 2, "a relative folder is refused")
t.eq(run([dir, dir]).status, 2, "one folder only")
t.eq(run(["/nonexistent-" + Date.now()]).stdout, "", "a missing folder lists nothing")
fs.rmSync(dir, { recursive: true, force: true })

process.exit(t.report("photos"))
