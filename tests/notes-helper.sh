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
fail=0
cases=0
check() {
  cases=$((cases + 1))
  if [[ $2 != "$3" ]]; then
    printf '     %s: expected %q, got %q\n' "$1" "$3" "$2"
    fail=1
  fi
}

n="$work/notes"
mkdir -p "$n/sub" "$work/outside"
printf '\n\n# Shopping\nmilk\n' >"$n/a.md"
touch -d '2026-01-01' "$n/a.md"
printf 'newer\n' >"$n/b.md"
printf 'one\ttwo\r\n' >"$n/tabs.md"
printf 'secret\n' >"$work/outside/secret.md"
ln -s "$work/outside/secret.md" "$n/link.md"
mkfifo "$n/fifo.md"
printf 'hidden\n' >"$n/.hidden.md"
printf 'odd\n' >"$n/odd name?.md"
printf 'text\n' >"$n/plain.txt"
printf 'deep\n' >"$n/sub/deep.md"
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
  echo "ok   notes-helper — $cases cases, FIFOs, links and ceilings included"
else
  echo "FAIL notes-helper"
fi
exit "$fail"
