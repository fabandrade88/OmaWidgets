// Disks and network for the storage card: how full each filesystem is, and how
// fast the machine is sending and receiving.
//
// Both inputs are text another program produced — `df` for the disks, the
// kernel's /proc/net/dev for the network — so both are parsed defensively,
// bounded, and anything that does not look like a row is skipped.

var MAX_DISKS = 6
var MAX_IFACES = 64

// Filesystems worth a row: real ones on a disk the user can fill. Everything in
// memory or virtual — tmpfs, overlay, squashfs snaps — is left out, and so is
// anything mounted for the system's own use rather than the user's.
var SKIP_TYPES = ["tmpfs", "devtmpfs", "efivarfs", "overlay", "squashfs", "ramfs", "proc", "sysfs",
  "cgroup2", "autofs", "fuse.portal", "fuse.gvfsd-fuse", "nsfs", "tracefs", "debugfs"]
var SKIP_PREFIXES = ["/boot", "/efi", "/var/lib/docker", "/var/lib/containers", "/snap", "/run/user"]

function whole(value) {
  var n = Number(value)
  return isFinite(n) && n >= 0 ? n : -1
}

// `df -B1 --output=source,fstype,size,used,avail,target` output, as disks.
// The target is the last column and may contain spaces, so it is everything
// after the fifth field. A device mounted in several places (btrfs subvolumes)
// is one disk, under its shortest mount point.
function parseDf(text) {
  var lines = String(text || "").split("\n")
  var byDevice = {}
  var order = []
  for (var i = 1; i < lines.length && i < 512; i++) {
    var m = /^(\S+)\s+(\S+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\/.*)$/.exec(lines[i])
    if (!m) continue
    var target = m[6].replace(/[\u0000-\u001F\u007F\u202A-\u202E\u2066-\u2069\u200B-\u200F\u061C\uFEFF\u00AD\u0080-\u009F\u2028\u2029]/g, "").slice(0, 128)
    if (SKIP_TYPES.indexOf(m[2]) !== -1 || skipped(target)) continue
    var disk = { source: m[1].slice(0, 128), type: m[2], size: whole(m[3]), used: whole(m[4]),
      avail: whole(m[5]), target: target }
    if (!(disk.size > 0)) continue
    var key = "d:" + disk.source
    if (!Object.prototype.hasOwnProperty.call(byDevice, key)) { order.push(key); byDevice[key] = disk }
    else if (target.length < byDevice[key].target.length) byDevice[key] = disk
  }
  var out = order.map(function (k) { return byDevice[k] })
  out.sort(function (a, b) { return rank(a.target) - rank(b.target) || (a.target < b.target ? -1 : 1) })
  return out.slice(0, MAX_DISKS)
}

function skipped(target) {
  for (var i = 0; i < SKIP_PREFIXES.length; i++) {
    var p = SKIP_PREFIXES[i]
    if (target === p || target.indexOf(p + "/") === 0) return true
  }
  return false
}

// The root first, then home, then everything else by name.
function rank(target) {
  return target === "/" ? 0 : (target === "/home" ? 1 : 2)
}

// How full: used over what the user could have, which is what df's Use% means
// (the space reserved for root is neither).
function fraction(disk) {
  var total = disk.used + disk.avail
  return total > 0 ? Math.max(0, Math.min(1, disk.used / total)) : -1
}

// "/", "home", or the last part of a removable drive's mount point.
function label(disk) {
  if (disk.target === "/") return "/"
  var parts = disk.target.split("/").filter(function (p) { return p !== "" })
  return parts.length > 0 ? parts[parts.length - 1] : disk.target
}

// Interfaces that are the machine talking to the world. Loopback is not, and
// neither are the bridges and veths containers make, nor a VPN's tunnel: its
// traffic already crossed the physical interface once, encrypted, and counting
// the tunnel too would count every byte twice.
var VIRTUAL = /^(lo|veth|docker|br-|virbr|vnet|vmnet|vboxnet|cni|flannel|podman|kube|dummy|tun|tap|wg|tailscale|zt|nordlynx|proton|ipsec)/

// /proc/net/dev as { "i:iface": { rx, tx } }, physical interfaces only.
function parseNetDev(text) {
  var out = {}
  var lines = String(text || "").split("\n")
  var count = 0
  for (var i = 2; i < lines.length && count < MAX_IFACES; i++) {
    var m = /^\s*([^:\s]+):\s*(\d+)(?:\s+\d+){7}\s+(\d+)/.exec(lines[i])
    if (!m || VIRTUAL.test(m[1])) continue
    out["i:" + m[1]] = { rx: whole(m[2]), tx: whole(m[3]) }
    count++
  }
  return out
}

// Bytes a second down and up between two readings `seconds` apart. A counter
// that went backwards — an interface that came back, a wrap — counts as nothing
// for that interface rather than as a huge negative or positive burst.
function rates(previous, next, seconds) {
  var down = 0, up = 0
  if (!previous || !next || !(seconds > 0)) return { down: -1, up: -1 }
  for (var key in next) {
    if (!Object.prototype.hasOwnProperty.call(next, key) || !Object.prototype.hasOwnProperty.call(previous, key)) continue
    var a = previous[key], b = next[key]
    if (b.rx >= a.rx && a.rx >= 0) down += b.rx - a.rx
    if (b.tx >= a.tx && a.tx >= 0) up += b.tx - a.tx
  }
  return { down: down / seconds, up: up / seconds }
}

// A history of raw rates, oldest first, `cap` long. Series.js clamps to 0..1,
// which a rate in bytes is not, so these are kept raw and scaled to draw.
function remember(history, value, cap) {
  var out = (Array.isArray(history) ? history : []).slice(-(Math.max(1, cap) - 1))
  out.push(isFinite(value) && value >= 0 ? value : -1)
  while (out.length < cap) out.unshift(-1)
  return out
}

// The same history as fractions of its own peak, for HistoryGraph. A quiet
// minute is not drawn as full bars: the scale never drops below 64 KB/s.
function scaled(history) {
  var list = Array.isArray(history) ? history : []
  var peak = 64000
  for (var i = 0; i < list.length; i++) if (list[i] > peak) peak = list[i]
  return list.map(function (v) { return v < 0 ? -1 : v / peak })
}

// 999 B, 12.4 KB, 3.1 MB, 1.2 GB: decimal units, as network speeds and disk
// sizes are sold. A negative value is unknown.
function bytes(value) {
  var n = Number(value)
  if (!isFinite(n) || n < 0) return "—"
  var units = ["B", "KB", "MB", "GB", "TB", "PB"]
  var i = 0
  while (n >= 1000 && i < units.length - 1) { n /= 1000; i++ }
  return (i === 0 || n >= 100 ? String(Math.round(n)) : n.toFixed(1)) + " " + units[i]
}

function rate(value) {
  return Number(value) < 0 ? "—" : bytes(value) + "/s"
}

if (typeof module !== "undefined") {
  module.exports = {
    MAX_DISKS: MAX_DISKS, parseDf: parseDf, fraction: fraction, label: label,
    parseNetDev: parseNetDev, rates: rates, remember: remember, scaled: scaled,
    bytes: bytes, rate: rate
  }
}
