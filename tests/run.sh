#!/usr/bin/env bash
#
# Everything that can be checked without a running compositor:
#
#   1. the manifest, against the same schema the shell enforces
#   2. the pure-JS model, under node
#   3. the QML, under qmllint
#   4. the shell scripts, under shellcheck
#   5. the hardware probe, and the fetch helper against a hostile server
#   6. the 200-line-per-file limit this repo holds itself to
#
# The QML step needs an import root containing a `qs` directory, because the
# shell's singletons declare `module qs.Commons`. Quickshell maps its config root
# to `qs` itself; qmllint needs to be told.
set -euo pipefail
cd "$(dirname "$0")/.."

OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
QMLLINT="${QMLLINT:-/usr/lib/qt6/bin/qmllint}"
status=0

step() { printf '\n\033[1m%s\033[0m\n' "$1"; }

step "manifest"
if command -v omarchy-plugin-validate >/dev/null 2>&1; then
  omarchy-plugin-validate . && echo "ok   manifest — passes the shell's own validator"
else
  jq -e . manifest.json >/dev/null && echo "ok   manifest — valid JSON (omarchy-plugin-validate not on PATH)"
fi
# The marketplace's own limits for community manifests, which the shell's
# validator does not apply: 1.11.0's first description was 547 characters and
# the verification bot refused it as "update-compatibility-invalid".
if jq -e '(.id|length) <= 128 and (.name|length) <= 120 and (.version|length) <= 64
    and (.author|length) <= 120 and (.description|length) <= 500 and (.license|length) <= 120' \
    manifest.json >/dev/null; then
  echo "ok   manifest — within the marketplace's field limits"
else
  echo "FAIL manifest — a field is over the marketplace's limits (description 500, name 120, …)"; status=1
fi

# Qt 6.12 has a Color type of its own that shadows the theme's: Omarchy 4.5+
# reads the theme only as Commons.Color, and the marketplace flags a bare one
# (qt612-unqualified-color). A grep that could not run (exit 2) is a failure,
# never a pass: an earlier guard named a missing folder and passed blind.
rc=0
grep -rnP --exclude-dir=.git --exclude-dir=tests --exclude-dir=qs --include='*.qml' \
  '(?<![.\w$])Color\.\w|\btarget\s*:\s*Color\b' . || rc=$?
case $rc in
  0) echo "FAIL manifest — the theme's Color used unqualified; write Commons.Color"; status=1 ;;
  1) echo "ok   manifest — the theme's Color is always qualified (Qt 6.12)" ;;
  *) echo "FAIL manifest — the Color guard could not run (grep exit $rc)"; status=1 ;;
esac

step "model"
for test in tests/*.test.js; do
  node "$test" || status=1
done

step "qml"
if [[ -x $QMLLINT ]]; then
  root=$(mktemp -d)
  trap 'rm -rf "$root"' EXIT
  ln -sfn "$OMARCHY_PATH/shell" "$root/qs"
  # Only the diagnostics that mean something here. qmllint cannot see into the
  # inline QtObject sub-objects the theme singletons are built from (Style.font,
  # Color.popups), cannot resolve `root` or `modelData` from inside a Component or
  # a Repeater delegate, and does not know Quickshell registers PanelWindow — all
  # of which the first-party Omarchy plugins trip too.
  if find . -name '*.qml' -not -path './.git/*' -print0 |
    xargs -0 "$QMLLINT" -I "$root" -I /usr/lib/qt6/qml 2>&1 |
    grep -E '\[(property-override|unused-imports|deprecated|incompatible-type|duplicate-property-binding|read-only-property|missing-type|non-list-property|var-used-before-declaration|invalid-lint-directive)\]$'; then
    echo "FAIL qml — see above"
    status=1
  else
    echo "ok   qml — no actionable qmllint diagnostics"
  fi
else
  echo "skip qml — $QMLLINT not installed (qt6-declarative-tools)"
fi

step "shell"
if command -v shellcheck >/dev/null 2>&1; then
  # -x follows the files the scripts source, from the scripts' own directory.
  if shellcheck -x -P SCRIPTDIR scripts/*; then echo "ok   shell — shellcheck is clean"; else status=1; fi
else
  echo "skip shell — shellcheck not installed"
fi

step "probe-gpu"
./tests/probe-gpu.sh || status=1

step "image-check"
./tests/image-check.sh || status=1

step "fetch"
./tests/fetch.sh || status=1
./tests/prune.sh || status=1

step "calendar-helper"
./tests/calendar.sh || status=1

step "notes-helper"
./tests/notes-helper.sh || status=1

step "notes-service"
./tests/notes-service.sh || status=1

step "size"
# The limit is a design constraint, not a style preference: a file that outgrows
# it is doing more than one job. Enforced so it cannot drift.
over=0
while IFS= read -r file; do
  lines=$(wc -l <"$file")
  if ((lines > 200)); then
    printf '     %-32s %s lines\n' "$file" "$lines"
    over=$((over + 1))
  fi
done < <(git ls-files '*.qml' '*.js' 'scripts/*' 'tests/*' 2>/dev/null || find . -path ./.git -prune -o -type f \( -name '*.qml' -o -name '*.js' \) -print)
if ((over > 0)); then
  echo "FAIL size — $over file(s) over 200 lines"
  status=1
else
  echo "ok   size — every source file is 200 lines or fewer"
fi

step "probe"
if output=$(./scripts/omawidgets-probe); then
  printf '%s\n' "$output" | sed 's/^/     /'
  echo "ok   probe — exited 0 on this machine"
else
  echo "FAIL probe — non-zero exit"
  status=1
fi
if ./scripts/omawidgets-probe unexpected-argument >/dev/null 2>&1; then
  echo "FAIL probe — accepted an argument"
  status=1
else
  echo "ok   probe — refuses arguments"
fi

printf '\n'
((status == 0)) && echo "all checks passed" || echo "there were failures"
exit "$status"
