#!/usr/bin/env bash
#
# scripts/omawidgets-calendar against what a calendar folder could hold: a FIFO,
# a symlink out of it, files too big, too deep, and arguments that are not
# absolute folders.
set -uo pipefail
cd "$(dirname "$0")/.."
script=scripts/omawidgets-calendar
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

mkdir -p "$work/cal/a/b/c/d/e" "$work/outside"
printf 'BEGIN:VEVENT\nSUMMARY:kept\nEND:VEVENT\n' >"$work/cal/a/one.ics"
printf 'SUMMARY:too deep\n' >"$work/cal/a/b/c/d/e/deep.ics"
printf 'SUMMARY:not ics\n' >"$work/cal/a/notes.txt"
printf 'SUMMARY:secret\n' >"$work/outside/secret.ics"
ln -s "$work/outside/secret.ics" "$work/cal/a/link.ics"
ln -s "$work/outside" "$work/cal/a/linkdir"
mkfifo "$work/cal/a/fifo.ics"
head -c 600000 /dev/zero | tr '\0' 'x' >"$work/cal/a/huge.ics"

out=$(timeout 15 bash "$script" "$work/cal")
check "exit status" "$?" "0"
check "reads a calendar file" "$(grep -c 'SUMMARY:kept' <<<"$out")" "1"
check "stops at four levels" "$(grep -c 'too deep' <<<"$out")" "0"
check "reads only .ics" "$(grep -c 'not ics' <<<"$out")" "0"
check "follows no symlink inside" "$(grep -c 'secret' <<<"$out")" "0"
check "skips an oversized file" "$(grep -c 'xxxx' <<<"$out")" "0"

ln -s "$work/cal" "$work/top"
check "follows a symlinked folder given as the argument" \
  "$(timeout 15 bash "$script" "$work/top" | grep -c 'SUMMARY:kept')" "1"

for i in $(seq 1 30); do head -c 200000 /dev/zero | tr '\0' 'y' >"$work/cal/a/big$i.ics"; done
check "caps the total at 4 MB" "$(timeout 15 bash "$script" "$work/cal" | wc -c)" "4194304"

for bad in "relative/path" "-delete" "$work/cal/../cal" "" "$(printf '/tmp\nx')"; do
  timeout 5 bash "$script" "$bad" >/dev/null 2>&1
  check "refuses '$bad'" "$?" "2"
done
timeout 5 bash "$script" >/dev/null 2>&1
check "refuses no folder" "$?" "2"
timeout 5 bash "$script" /a /b /c /d /e >/dev/null 2>&1
check "refuses five folders" "$?" "2"
check "a missing folder is no output" "$(timeout 5 bash "$script" "$work/nope"; echo "rc=$?")" "rc=0"

if ((fail == 0)); then
  echo "ok   calendar-helper — $cases cases, FIFOs, links and ceilings included"
else
  echo "FAIL calendar-helper"
fi
exit "$fail"
