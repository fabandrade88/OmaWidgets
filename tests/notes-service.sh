#!/usr/bin/env bash
#
# The notes service itself, headless in Quickshell, against notes another
# program changes: a note changed elsewhere is never written over, whether the
# card had unsaved words or was only open in the editor; ordinary saves never
# cry conflict; a note too big to edit is not loaded at all. Skipped where
# Quickshell is not installed.
set -uo pipefail
cd "$(dirname "$0")/.."
repo=$PWD
command -v quickshell >/dev/null || { echo "skip notes-service — quickshell not installed"; exit 0; }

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

# run <name> <steps>: each step is a JS statement run 700 ms after the last,
# with `svc` the service and `ext(file, text)` an outside write to a note.
run() {
  local dir=$work/$1
  mkdir -p "$dir/cfg" "$dir/state/omawidgets/notes" "$dir/run"
  notes=$dir/state/omawidgets/notes
  (cd "$notes" && eval "$setup")
  local steps="" i=0 line
  while IFS= read -r line; do
    [[ -z $line ]] && continue
    i=$((i + 1))
    steps+="      if (step === $i) { $line }"$'\n'
  done <<<"$2"
  cat >"$dir/cfg/shell.qml" <<EOF
import QtQuick
import Quickshell
import "file://$repo/services"
ShellRoot {
  NotesService { id: svc }
  property int step: -1
  function ext(file, text) { Quickshell.execDetached(["sh", "-c", 'printf "%s" "\$1" > "\$2"', "sh", text, "$notes/" + file]) }
  function say(key, value) { console.log("RESULT " + key + "=" + JSON.stringify(value)) }
  Timer { interval: 700; repeat: true; running: true
    onTriggered: { step++
$steps
      if (step === $((i + 2))) Qt.quit() } }
}
EOF
  raw=$(XDG_STATE_HOME=$dir/state XDG_RUNTIME_DIR=$dir/run XDG_CACHE_HOME=$dir/cache XDG_CONFIG_HOME=$dir/config \
    XDG_DATA_HOME=$dir/data QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 \
    timeout 60 quickshell -p "$dir/cfg/shell.qml" 2>&1)
  out=$(grep -o "RESULT .*" <<<"$raw" | sed "s/^RESULT //")
  [[ -n ${NOTES_SERVICE_DEBUG-} ]] && printf "%s\n" "$raw" >&2
}
result() { sed -n "s/^$1=//p" <<<"$out" | tail -n1; }
file() { if [[ -e $notes/$1 ]]; then cat -- "$notes/$1"; else echo "(absent)"; fi; }

# Open in the editor, nothing unsaved, a save already landed: an outside
# change, then a keystroke on the text the editor still holds.
setup="printf 'line one\n' > a.md"
run editing '
svc.show("a.md")
svc.editing = true; svc.setText(svc.text + " typed1", "a.md")
svc.saveNow()
ext("a.md", "EXTERNAL\n")
svc.setText("line one\n typed1 typed2", "a.md")
svc.saveNow()
say("current", svc.current); say("conflictOf", svc.conflictOf)
svc.editing = false
svc.show("a.md")
say("shown", svc.text)
'
check "editing: the outside change stays" "$(file a.md)" "EXTERNAL"
check "editing: the words go to a copy" "$(file a-conflict.md)" $'line one\n typed1 typed2'
check "editing: the card opens the copy" "$(result current)" '"a-conflict.md"'
check "editing: and says whose it is" "$(result conflictOf)" '"a.md"'
check "editing: the note then shows the outside version" "$(result shown)" '"EXTERNAL\n"'

# Unsaved words when the outside change lands.
setup="printf 'base\n' > b.md"
run dirty '
svc.show("b.md")
ext("b.md", "theirs\n"); svc.setText(svc.text + "mine", "b.md")
say("current", svc.current)
'
check "unsaved: the outside change stays" "$(file b.md)" "theirs"
check "unsaved: the words go to a copy" "$(file b-conflict.md)" $'base\nmine'

# Ordinary use: saves in a row, an outside change read while untouched, odd
# bytes, a new note. None of it may make a copy.
setup="printf 'plain\n' > p.md; printf '\xef\xbb\xbfbom\r\n' > bom.md; head -c 70000 /dev/zero | tr '\0' x > big.md; printf 'caf\xe9 latin1\n' > latin.md"
run ordinary '
svc.show("p.md")
svc.setText(svc.text + "1", "p.md"); svc.saveNow()
svc.setText(svc.text + "2", "p.md"); svc.saveNow()
ext("p.md", "outside\n")
svc.setText(svc.text + "3", "p.md"); svc.saveNow()
svc.show("bom.md")
svc.setText(svc.text + "1", "bom.md"); svc.saveNow()
svc.setText(svc.text + "2", "bom.md"); svc.saveNow()
svc.newNote("first")
svc.setText(svc.text + " second", svc.current); svc.saveNow()
svc.setText(svc.text + " third", svc.current); svc.saveNow()
svc.show("big.md")
say("big", { oversized: svc.oversized, loaded: svc.loaded, chars: svc.text.length })
svc.show("latin.md")
svc.setText(svc.text + "typed", "latin.md"); svc.saveNow(); say("latin", { foreign: svc.foreign, oversized: svc.oversized })
'
check "ordinary: saves in a row" "$(file p.md)" $'outside\n3'
check "ordinary: a BOM and CRLF" "$(file bom.md)" $'bom\n12'
check "ordinary: a new note" "$(cat "$notes"/note-*.md 2>/dev/null)" "first second third"
check "ordinary: no copy made" "$(find "$notes" -name '*-conflict*' | wc -l)" "0"
check "ordinary: a note over 64 KB is not loaded" "$(result big)" '{"oversized":true,"loaded":false,"chars":0}'
check "ordinary: nor written" "$(wc -c <"$notes/big.md")" "70000"
check "ordinary: a note that is not UTF-8 is shown only" "$(result latin)" '{"foreign":true,"oversized":true}'
check "ordinary: and never written" "$(od -An -tx1 "$notes/latin.md" | tr -d ' \n')" "636166e9206c6174696e310a"

if ((fail == 0)); then
  echo "ok   notes-service — $cases cases, outside changes while editing included"
else
  echo "FAIL notes-service"
fi
exit "$fail"
