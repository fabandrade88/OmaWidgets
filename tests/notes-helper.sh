#!/usr/bin/env bash
#
# scripts/omawidgets-notes against what a notes folder could hold: a FIFO and a
# symlink named like notes, names that are not, a huge file, tabs in a first
# line, and arguments that are not absolute folders.
set -uo pipefail
cd "$(dirname "$0")/.."
script=scripts/omawidgets-notes
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fail=0 cases=0
check() {
  cases=$((cases + 1))
  [[ $2 == "$3" ]] || { printf '     %s: expected %q, got %q\n' "$1" "$3" "$2"; fail=1; }
}

n="$work/notes"
mkdir -p "$n/sub" "$work/outside"
printf '\n\n# Shopping\nmilk\n' >"$n/a.md"; touch -d '2026-01-01' "$n/a.md"
printf 'newer\n' >"$n/b.md"
printf 'one\ttwo\r\n' >"$n/tabs.md"
printf 'secret\n' >"$work/outside/secret.md"; ln -s "$work/outside/secret.md" "$n/link.md"
mkfifo "$n/fifo.md"
printf 'hidden\n' >"$n/.hidden.md"; printf 'odd\n' >"$n/odd name?.md"
printf 'text\n' >"$n/plain.txt"; printf 'deep\n' >"$n/sub/deep.md"
head -c 3000000 /dev/zero | tr '\0' 'x' >"$n/huge.md"

out=$(timeout 15 bash "$script" "$n")
check "exit status" "$?" "0"
check "lists the notes" "$(cut -f1 <<<"$out" | sort | tr '\n' ' ')" "a.md b.md huge.md tabs.md "
check "most recently changed first" "$(head -n1 <<<"$out" | cut -f1)" "$(ls -t "$n"/{a,b,tabs,huge}.md | head -n1 | xargs basename)"
check "first line with something on it" "$(grep '^a.md' <<<"$out" | cut -f3)" "# Shopping"
check "tabs inside a line become spaces" "$(grep '^tabs.md' <<<"$out" | cut -f3-)" "one two "
check "a huge note gives 200 bytes at most" "$(grep '^huge.md' <<<"$out" | cut -f3 | tr -d '\n' | wc -c)" "200"
check "seconds are a number" "$(grep -c -P '^[^\t]+\t\d+\t' <<<"$out")" "4"
check "follows no symlink" "$(grep -c secret <<<"$out")" "0"

# A name with a newline in it must not forge a line for a link beside it.
printf 'secret\n' >"$work/outside/victim.txt"; ln -s "$work/outside/victim.txt" "$n/zz.md"
printf 'x\n' >"$n/a"$'\n'"1999999999"$'\t'"zz.md"
out=$(timeout 15 bash "$script" "$n")
check "a newline in a name forges nothing" "$(grep -c 'zz.md' <<<"$out")" "0"

# Saving.
s="$work/save"; mkdir -p "$s"
printf 'hello\n' | bash "$script" --save "$s" new.md new
check "saves a new note" "$?:$(cat "$s/new.md")" "0:hello"
printf 'again\n' | bash "$script" --save "$s" new.md new
check "a new note never replaces one" "$?:$(cat "$s/new.md")" "3:hello"
md5() { md5sum -- "$1" | cut -d' ' -f1; }
printf 'edited\n' | bash "$script" --save "$s" new.md replace "$(md5 "$s/new.md")"
check "replaces a note still as it was read" "$?:$(cat "$s/new.md")" "0:edited"
seen=$(md5 "$s/new.md")
printf 'from a sync\n' >"$s/new.md"
printf 'typed here\n' | bash "$script" --save "$s" new.md replace "$seen"
check "never replaces a note changed elsewhere" "$?:$(cat "$s/new.md")" "7:from a sync"
printf 'typed here\n' | bash "$script" --save "$s" new.md replace none
check "nor one it knows nothing of" "$?:$(cat "$s/new.md")" "7:from a sync"
printf 'typed here\n' | bash "$script" --save "$s" new.md replace "$(md5 "$s/new.md")"
check "and replaces it once it has read it" "$?:$(cat "$s/new.md")" "0:typed here"
printf 'again\n' | bash "$script" --save "$s" gone.md replace "$seen"
check "a note deleted elsewhere is written again" "$?:$(cat "$s/gone.md")" "0:again"
printf 'x' | bash "$script" --save "$s" new.md replace
check "replace needs what the note held" "$?:$(cat "$s/new.md")" "2:typed here"
printf 'x' | bash "$script" --save "$s" new.md replace "$(md5 "$s/new.md")X"
check "and a real MD5" "$?:$(cat "$s/new.md")" "2:typed here"
printf 'x' | bash "$script" --save "$s" fresh.md new "$seen"
check "a new note takes no MD5" "$?:$(test -e "$s/fresh.md" && echo there || echo absent)" "2:absent"
check "private" "$(stat -c %a "$s/new.md")" "600"
printf 'keep\n' >"$work/outside/target.txt"; ln -s "$work/outside/target.txt" "$s/link.md"
printf 'evil\n' | bash "$script" --save "$s" link.md replace "$(md5 "$work/outside/target.txt")"
check "never writes through a link" "$?:$(cat "$work/outside/target.txt")" "4:keep"
mkfifo "$s/pipe.md"
printf 'x' | timeout 5 bash "$script" --save "$s" pipe.md replace none
check "refuses a FIFO" "$?" "4"
head -c 70000 /dev/zero | bash "$script" --save "$s" big.md new
check "refuses more than 64 KB" "$?:$(test -e "$s/big.md" && echo there || echo absent)" "6:absent"
printf 'x' | bash "$script" --save "$s" ../escape.md new
check "refuses a path in the name" "$?" "2"
printf 'x' | bash "$script" --save "$s" new.md overwrite
check "refuses an unknown mode" "$?" "2"
if command -v gcc >/dev/null; then
  printf '#include <errno.h>\nint link(const char *a, const char *b) { errno = EPERM; return -1; }\nint linkat(int a, const char *b, int c, const char *d, int e) { errno = EPERM; return -1; }\n' >"$work/nolink.c"
  gcc -shared -fPIC -o "$work/nolink.so" "$work/nolink.c"
  printf 'x' | LD_PRELOAD="$work/nolink.so" bash "$script" --save "$s" nolink.md new
  check "a folder without hard links still saves, replacing nothing" "$?:$(cat "$s/nolink.md")" "0:x"
  printf 'y' | LD_PRELOAD="$work/nolink.so" bash "$script" --save "$s" nolink.md new; check "nor there" "$?:$(cat "$s/nolink.md")" "3:x"
  # Another program creates the note in the instant before it is written again.
  printf '#include <errno.h>\n#include <stdio.h>\nstatic void put(const char *p) { FILE *f = fopen(p, "wx"); if (f) { fputs("theirs", f); fclose(f); } }\nint link(const char *a, const char *b) { put(b); errno = EEXIST; return -1; }\nint linkat(int a, const char *b, int c, const char *d, int e) { put(d); errno = EEXIST; return -1; }\n' >"$work/race.c"
  gcc -shared -fPIC -o "$work/race.so" "$work/race.c"
  printf 'mine' | LD_PRELOAD="$work/race.so" bash "$script" --save "$s" back.md replace "$seen"
  check "a deleted note back meanwhile has changed" "$?:$(cat "$s/back.md")" "7:theirs"
fi

# Reading: the MD5 of exactly the bytes given, then the bytes, bounded.
printf 'caf\xc3\xa9\r\n\xef\xbb\xbf\x00x' >"$s/read.md"
check "reads the note after its MD5" "$?:$(bash "$script" --read "$s" read.md | head -n1)" "0:$(md5 "$s/read.md")"
check "and every byte of it, untouched" "$(bash "$script" --read "$s" read.md | tail -c +34 | md5sum | cut -d' ' -f1)" "$(md5 "$s/read.md")"
head -c 70000 /dev/zero >"$s/huge.md"
check "reads nothing over 64 KB" "$(bash "$script" --read "$s" huge.md | wc -c)" "0"
bash "$script" --read "$s" huge.md >/dev/null; check "and says so" "$?" "6"
bash "$script" --read "$s" none.md; check "a missing note" "$?" "8"
printf 'caf\xe9\n' >"$s/latin.md"
check "bytes that are not UTF-8 are marked raw" "$(bash "$script" --read "$s" latin.md | head -n1)" "$(md5 "$s/latin.md") raw"
check "UTF-8 is not" "$(bash "$script" --read "$s" read.md | head -n1 | wc -c)" "33"
for bad in '\xf4\x90\x80\x80' '\xf8\x88\x80\x80\x80' '\xfc\x84\x80\x80\x80\x80'; do
  printf "a${bad}\n" >"$s/hi.md"
  check "beyond Unicode is raw too: $bad" "$(bash "$script" --read "$s" hi.md | head -n1)" "$(md5 "$s/hi.md") raw"
done
printf 'nul\0 \xef\xbf\xbd \xef\xbf\xbe\n' >"$s/hi.md"
check "NUL, U+FFFD and U+FFFE are UTF-8" "$(bash "$script" --read "$s" hi.md | head -n1)" "$(md5 "$s/hi.md")"; rm -f "$s/hi.md"
mkdir -p "$work/rt" && chmod 700 "$work/rt"
before=$(ls -A "$s" | sort)
XDG_RUNTIME_DIR="$work/rt" bash "$script" --read "$s" read.md >/dev/null
check "a read writes nothing in the notes folder" "$(ls -A "$s" | sort)" "$before"
check "nor leaves its copy behind" "$(ls -A "$work/rt" | wc -l)" "0"
chmod 500 "$s"; check "a read-only notes folder can still be read" "$(XDG_RUNTIME_DIR="$work/rt" bash "$script" --read "$s" read.md | head -n1)" "$(md5 "$s/read.md")"; chmod 700 "$s"
bash "$script" --read "$s" link.md; check "never reads through a link" "$?" "4"
timeout 5 bash "$script" --read "$s" pipe.md; check "nor a FIFO" "$?" "4"
bash "$script" --read "$s" ../x.md; check "nor a path" "$?" "2"
bash "$script" --read "$s"; check "needs a name" "$?" "2"
rm -f "$s/huge.md"

# The swap needs coreutils 9.5 (Omarchy has it; the CI's Ubuntu takes the rename).
exchange=0; [[ $(mv --help 2>/dev/null) == *--exchange* ]] && exchange=1
if command -v gcc >/dev/null; then
  # Changed between the check and the swap: the check after it sees theirs, put back.
  printf '#define _GNU_SOURCE\n#include <stdio.h>\n#include <dlfcn.h>\nstatic int done;\nint renameat2(int a, const char *b, int c, const char *d, unsigned f) {\n  int (*real)(int, const char *, int, const char *, unsigned) = dlsym(RTLD_NEXT, "renameat2");\n  if (!done++) { FILE *o = fopen(d, "w"); if (o) { fputs("theirs, mid-save", o); fclose(o); } }\n  return real(a, b, c, d, f);\n}\n' >"$work/midswap.c"
  gcc -shared -fPIC -o "$work/midswap.so" "$work/midswap.c" -ldl; printf 'base\n' >"$s/swap.md"
  printf 'mine' | LD_PRELOAD="$work/midswap.so" bash "$script" --save "$s" swap.md replace "$(md5 "$s/swap.md")"; rc=$?
  ((exchange)) && check "a change during the swap is swapped back" "$rc:$(cat "$s/swap.md")" "7:theirs, mid-save"
  # No exchange: theirs, moved aside and checked, is kept if changed (c), back (b) or both.
  printf '#define _GNU_SOURCE\n#include <stdio.h>\n#include <stdlib.h>\n#include <string.h>\n#include <errno.h>\n#include <fcntl.h>\n#include <dlfcn.h>\n#include <signal.h>\n#include <unistd.h>\n#include <sys/vfs.h>\n#include <sys/statvfs.h>\nint statfs(const char *p, struct statfs *b) { int (*real)(const char *, struct statfs *) = dlsym(RTLD_NEXT, "statfs"); int r = real(p, b); const char *m = getenv("ASIDE"); if (!r && m && strstr(m, "f")) b->f_type = 0x65735546; return r; }\nint statfs64(const char *p, struct statfs64 *b) { return statfs(p, (struct statfs *)b); }\nint statvfs(const char *p, struct statvfs *b) { int (*real)(const char *, struct statvfs *) = dlsym(RTLD_NEXT, "statvfs"); int r = real(p, b); const char *m = getenv("ASIDE"); if (!r && m && strstr(m, "f")) *(unsigned *)((char *)&b->f_namemax + sizeof b->f_namemax) = 0x65735546; return r; }\nint statvfs64(const char *p, struct statvfs64 *b) { return statvfs(p, (struct statvfs *)b); }\nstatic void put(const char *p, const char *t) { FILE *o = fopen(p, "w"); if (o) { fputs(t, o); fclose(o); } }\nint linkat(int a, const char *b, int c, const char *d, int f) { int (*real)(int, const char *, int, const char *, int) = dlsym(RTLD_NEXT, "linkat"); const char *m = getenv("ASIDE"); if (m && strstr(m, "n")) { errno = EPERM; return -1; } return real(a, b, c, d, f); }\nint renameat2(int a, const char *b, int c, const char *d, unsigned f) {\n  int (*real)(int, const char *, int, const char *, unsigned) = dlsym(RTLD_NEXT, "renameat2");\n  const char *m = getenv("ASIDE"); size_t n = strlen(b); int x = m && n > 6 && !strcmp(b + n - 6, "/as.md");\n  if (f & 2) { errno = EINVAL; return -1; }\n  if (x && strstr(m, "c")) put(b, "theirs, changed");\n  int r = real(a, b, c, d, f), e = errno;\n  if (x && strstr(m, "b")) put(b, "theirs, back");\n  if (x && strstr(m, "a")) { FILE *o = fopen(b, "a"); if (o) { fputs("appended", o); fclose(o); } }\n  if (x && strstr(m, "k")) kill(getppid(), SIGTERM);\n  errno = e; return r;\n}\nint renameat(int a, const char *b, int c, const char *d) { return renameat2(a, b, c, d, 0); }\nint rename(const char *b, const char *d) { return renameat2(AT_FDCWD, b, AT_FDCWD, d, 0); }\n' >"$work/aside.c"; gcc -shared -fPIC -o "$work/aside.so" "$work/aside.c" -ldl
  aside() { printf 'base\n' >"$s/as.md"; rm -f "$s"/as-recovered-*.md; printf 'mine' | ASIDE=$1 LD_PRELOAD="$work/aside.so" bash "$script" --save "$s" as.md replace "$(md5 "$s/as.md")"; echo "$?:$(cat "$s/as.md"):$(cat "$s"/as-recovered-*.md 2>/dev/null):$(ls -A "$s" | grep -c '^[.]displaced')"; }
  check "without an exchange it still replaces" "$(aside -)" "0:mine::0"
  check "without one, a change before the move aside is kept" "$(aside c)" "7:theirs, changed::0"
  check "without one, a note made again after it is kept" "$(aside b)" "7:theirs, back:base:0"
  check "without one, both are kept when both happen" "$(aside cb)" "7:theirs, back:theirs, changed:0"
  check "without one, a writer appending meanwhile loses nothing" "$(aside a)" "7:appended:base:0"
  check "without one, a save stopped meanwhile puts the note back" "$(aside k)" "143:base::0"
  check "without one or hard links (exfat), it still replaces" "$(aside n)" "0:mine::0"
  check "with no way to place a file safely (FUSE), it fails, replacing nothing" "$(aside nf)" "5:base::0"
  # Deleted and made again in the instant of the swap: that note is not written over.
  printf '#define _GNU_SOURCE\n#include <stdio.h>\n#include <errno.h>\n#include <unistd.h>\n#include <dlfcn.h>\nint renameat2(int a, const char *b, int c, const char *d, unsigned f) {\n  int (*real)(int, const char *, int, const char *, unsigned) = dlsym(RTLD_NEXT, "renameat2");\n  unlink(d); int r = real(a, b, c, d, f); int e = errno;\n  FILE *o = fopen(d, "w"); if (o) { fputs("theirs, recreated", o); fclose(o); }\n  errno = e; return r;\n}\n' >"$work/gone.c"
  gcc -shared -fPIC -o "$work/gone.so" "$work/gone.c" -ldl; printf 'base\n' >"$s/gone2.md"
  printf 'mine' | LD_PRELOAD="$work/gone.so" bash "$script" --save "$s" gone2.md replace "$(md5 "$s/gone2.md")"; rc=$?
  ((exchange)) && check "a note made again during the swap is not written over" "$rc:$(cat "$s/gone2.md")" "7:theirs, recreated"
  # The file being read is replaced while it is read: nothing is believed.
  printf '#define _GNU_SOURCE\n#include <stdio.h>\n#include <string.h>\n#include <fcntl.h>\n#include <stdarg.h>\n#include <dlfcn.h>\nstatic void swap(const char *p) { size_t n = strlen(p); if (n > 7 && !strcmp(p + n - 7, "/sw2.md")) { char t[4096]; snprintf(t, sizeof t, "%%s.new", p); FILE *o = fopen(t, "w"); if (o) { fputs("other", o); fclose(o); rename(t, p); } } }\n#define HOOK(name) int name(const char *p, int f, ...) { va_list a; va_start(a, f); int m = va_arg(a, int); va_end(a); int (*real)(const char *, int, ...) = dlsym(RTLD_NEXT, #name); int r = real(p, f, m); swap(p); return r; }\nHOOK(open)\nHOOK(open64)\n' >"$work/swapread.c"
  gcc -shared -fPIC -o "$work/swapread.so" "$work/swapread.c" -ldl
  printf 'first\n' >"$s/sw2.md"
  LD_PRELOAD="$work/swapread.so" bash "$script" --read "$s" sw2.md >/dev/null
  check "a note replaced while it is read is not believed" "$?" "5"
  # A link swapped in while the note is opened, and the note put back after:
  # the name looks unchanged, but what was opened is not the note.
  printf 'SECRET\n' >"$work/outside/secret.txt"
  printf '#define _GNU_SOURCE\n#include <stdio.h>\n#include <string.h>\n#include <stdlib.h>\n#include <unistd.h>\n#include <fcntl.h>\n#include <stdarg.h>\n#include <dlfcn.h>\nstatic int hit(const char *p) { size_t n = strlen(p); return n > 7 && !strcmp(p + n - 7, "/lnk.md"); }\n#define HOOK(name) int name(const char *p, int f, ...) { va_list a; va_start(a, f); int m = va_arg(a, int); va_end(a); int (*real)(const char *, int, ...) = dlsym(RTLD_NEXT, #name); if (!hit(p)) return real(p, f, m); char t[4096]; snprintf(t, sizeof t, "%%s.away", p); rename(p, t); symlink(getenv("SECRET"), p); int r = real(p, f, m); unlink(p); rename(t, p); return r; }\nHOOK(open)\nHOOK(open64)\n' >"$work/linkswap.c"
  gcc -shared -fPIC -o "$work/linkswap.so" "$work/linkswap.c" -ldl
  printf 'the note\n' >"$s/lnk.md"; out=$(SECRET="$work/outside/secret.txt" LD_PRELOAD="$work/linkswap.so" bash "$script" --read "$s" lnk.md)
  check "a link swapped in and back is not read" "$?:$(grep -c SECRET <<<"$out")" "5:0"
fi
# A save's copy just swapped out keeps its old mtime; the cleanup goes by ctime.
printf 'theirs\n' >"$s/.saving.oldmtime" && touch -d '2 hours ago' "$s/.saving.oldmtime"
mv "$s/.saving.oldmtime" "$s/.saving.renamed"
bash "$script" "$s" >/dev/null
check "the cleanup spares a copy just swapped out" "$(test -e "$s/.saving.renamed" && echo kept)" "kept"
rm -f "$s/.saving.renamed"
check "leaves no temporary files" "$(find "$s" -name '.saving.*' | wc -l)" "0"

# The listing puts back what a killed save left hidden (the minute's wait taken out).
o="$work/orphans"; mkdir -p "$o"; sed 's/ -cmin +1 / /' "$script" >"$work/h"; printf 'new\n' >"$o/diff.md"
for f in AAAAaaaa.free:lost BBBBbbbb.same:same CCCCcccc.diff:old short.x:x; do printf '%s\n' "${f#*:}" >"$o/.displaced.${f%:*}.md"; done
printf 'same\n' >"$o/same.md"; flock "$o" bash "$work/h" "$o" >/dev/null; held=$(ls -A "$o" | wc -l); bash "$work/h" "$o" >/dev/null
check "a hidden note waits for a save, then goes back, beside, or away" "$held $(cd "$o" && grep -r . | LC_ALL=C sort | tr '\n' ' ')" "6 .displaced.short.x.md:x diff-recovered-CCCCcccc.md:old diff.md:new free.md:lost same.md:same "

# A notes folder that is itself a link is followed.
mkdir -p "$work/real"
printf 'linked\n' >"$work/real/r.md"
ln -s "$work/real" "$work/linked"
check "a linked folder is listed" "$(timeout 5 bash "$script" "$work/linked" | cut -f1)" "r.md"

for i in $(seq 1 150); do printf 'n\n' >"$n/n$i.md"; done
check "at most a hundred" "$(timeout 15 bash "$script" "$n" | wc -l)" "100"

timeout 5 bash "$script" relative/folder >/dev/null 2>&1
check "refuses a relative folder" "$?" "2"
timeout 5 bash "$script" "$work/../etc" >/dev/null 2>&1
check "refuses .." "$?" "2"
timeout 5 bash "$script" >/dev/null 2>&1
check "refuses no folder" "$?" "2"
timeout 5 bash "$script" "$n" "$n" >/dev/null 2>&1
check "refuses two folders" "$?" "2"
check "a missing folder is no output" "$(timeout 5 bash "$script" "$work/nope"; echo "rc=$?")" "rc=0"

if ((fail == 0)); then
  echo "ok   notes-helper — $cases cases, FIFOs, links and ceilings included$( ((exchange)) || echo "; no mv --exchange here, so the two races during the swap were skipped")"
else
  echo "FAIL notes-helper"
fi
exit "$fail"
