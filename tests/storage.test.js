// The storage card's model: df's table and /proc/net/dev, as this machine and
// a hostile one could print them.
var t = require("./harness.js")
var Storage = require("../model/Storage.js")

var DF = [
  "Filesystem       Type        1B-blocks        Used        Avail Mounted on",
  "dev              devtmpfs   8036532224           0   8036532224 /dev",
  "run              tmpfs      8153870336     1933312   8151937024 /run",
  "efivarfs         efivarfs       274332      174564        94648 /sys/firmware/efi/efivars",
  "/dev/mapper/root btrfs    509943480320 76190937088 432734146560 /home",
  "/dev/mapper/root btrfs    509943480320 76190937088 432734146560 /",
  "/dev/mapper/root btrfs    509943480320 76190937088 432734146560 /var/log",
  "/dev/nvme0n1p1   vfat       1071624192   183500800    888123392 /boot",
  "/dev/sdb1        exfat     64000000000 60000000000   4000000000 /run/media/me/USB Stick",
  "/dev/loop3       squashfs     58720256    58720256            0 /snap/core/1",
  ""
].join("\n")

var disks = Storage.parseDf(DF)
t.eq(disks.length, 2, "virtual filesystems, /boot and snaps are left out")
t.eq(disks[0].target, "/", "a device mounted several times is one disk, under its shortest mount")
t.eq(disks[1].target, "/run/media/me/USB Stick", "a mount point with spaces is kept whole")
t.eq(Storage.label(disks[1]), "USB Stick", "a removable drive is labelled by its last folder")
t.eq(Storage.label(disks[0]), "/", "the root is /")
t.eq(Math.round(Storage.fraction(disks[0]) * 100), 15, "used over used plus available")
t.eq(Math.round(Storage.fraction(disks[1]) * 100), 94, "a nearly full drive")

var hostile = Storage.parseDf([
  "header",
  "/dev/x ext4 notanumber 1 1 /a",
  "/dev/y ext4 100 10 90 relative/path",
  "/dev/z ext4 0 0 0 /empty",
  "/dev/w ext4 100 10 90 /evil\u001b[31m\u0007name",
  "/dev/v ext4 -5 1 1 /neg"
].join("\n"))
t.eq(hostile.length, 1, "malformed, relative, empty and negative rows are skipped")
t.ok(!/[\u0000-\u001F]/.test(hostile[0].target), "control characters are stripped from a mount point")
var many = ["h"]
for (var i = 0; i < 100; i++) many.push("/dev/d" + i + " ext4 100 10 90 /m" + i)
t.eq(Storage.parseDf(many.join("\n")).length, Storage.MAX_DISKS, "the number of disks is bounded")
t.deep(Storage.parseDf(""), [], "no output is no disks")
t.deep(Storage.parseDf(null), [], "null is no disks")

var NET1 = [
  "Inter-|   Receive                                                |  Transmit",
  " face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed",
  "    lo: 1000000    100    0    0    0     0          0         0  1000000    100    0    0    0     0       0          0",
  "wlp0s20f3: 4000000 3000 0 0 0 0 0 0 700000 2000 0 0 0 0 0 0",
  "tailscale0: 100000 10 0 0 0 0 0 0 69000 10 0 0 0 0 0 0",
  "docker0: 900000 10 0 0 0 0 0 0 900000 10 0 0 0 0 0 0",
  "enp3s0: 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0"
].join("\n")
var net1 = Storage.parseNetDev(NET1)
t.deep(Object.keys(net1).sort(), ["i:enp3s0", "i:wlp0s20f3"], "loopback, tunnels and bridges are left out")
var net2 = Storage.parseNetDev(NET1.replace("4000000 3000", "6000000 3000").replace(" 700000 2000", " 900000 2000"))
var r = Storage.rates(net1, net2, 2)
t.eq(r.down, 1000000, "bytes received per second")
t.eq(r.up, 100000, "bytes sent per second")
var reset = Storage.parseNetDev(NET1.replace("4000000 3000", "10 3000"))
t.eq(Storage.rates(net1, reset, 2).down, 0, "a counter that went backwards counts as nothing")
t.eq(Storage.rates(null, net1, 2).down, -1, "one reading alone is no rate")
t.eq(Storage.rates(net1, net2, 0).down, -1, "no time between readings is no rate")
var protoKey = Storage.parseNetDev("a\nb\n__proto__: 1 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0\n")
t.ok(Object.getPrototypeOf(protoKey) === Object.prototype, "an interface named __proto__ pollutes nothing")

var h = Storage.remember([], 5, 4)
t.deep(h, [-1, -1, -1, 5], "history fills from the right")
h = Storage.remember(Storage.remember(Storage.remember(h, 6, 4), 7, 4), 8, 4)
t.deep(h, [5, 6, 7, 8], "and keeps its length")
t.deep(Storage.remember(h, NaN, 4), [6, 7, 8, -1], "a bad value is unknown")
t.deep(Storage.scaled([-1, 32000, 128000]), [-1, 0.25, 1], "scaled to the peak")
t.deep(Storage.scaled([0, 32000]), [0, 0.5], "but never to less than 64 KB/s")

t.eq(Storage.bytes(999), "999 B", "bytes")
t.eq(Storage.bytes(12400), "12.4 KB", "kilobytes")
t.eq(Storage.bytes(509943480320), "510 GB", "gigabytes")
t.eq(Storage.bytes(-1), "—", "unknown")
t.eq(Storage.rate(1500000), "1.5 MB/s", "a rate")

process.exit(t.report("storage"))
