#!/usr/bin/env bash
#
# The fetch helper's pruning. Pictures can be 16 MB each in a tmpfs that lives
# in RAM, so only the newest two photo copies are kept; other kinds keep seven.
set -uo pipefail
cd "$(dirname "$0")/.."

command -v python3 >/dev/null 2>&1 || { echo "skip prune — python3 not installed"; exit 0; }

SCRIPT=scripts/omawidgets-fetch
RUNTIME=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
OUT_DIR="$RUNTIME/omawidgets/test-prune"
rm -rf -- "$OUT_DIR"
mkdir -p -- "$OUT_DIR"
trap 'rm -rf -- "$OUT_DIR"' EXIT

python3 -c 'import sys; sys.stdout.buffer.write(bytes.fromhex(
  "89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c489"
  "0000000a49444154789c6360000002000100ffff03000006000557bfabd40000000049454e44ae426082"))' > "$OUT_DIR/tiny.png"

count() { find "$OUT_DIR" -maxdepth 1 -name "$1-*.img" | wc -l; }

for i in 1 2 3 4 5 6 7 8 9 10; do
  bash "$SCRIPT" "$OUT_DIR/tiny.png" "$OUT_DIR/photo-$i.img" 65536 local-image >/dev/null 2>&1
  bash "$SCRIPT" "$OUT_DIR/tiny.png" "$OUT_DIR/art-$i.img" 65536 local-image >/dev/null 2>&1
  # Distinct times, oldest first, so "newest" means something.
  touch -d "-$((20 - i)) minutes" "$OUT_DIR/photo-$i.img" "$OUT_DIR/art-$i.img" 2>/dev/null
done

photos=$(count photo); art=$(count art)
if (( photos == 3 && art == 8 )) && [[ -f $OUT_DIR/photo-10.img ]]; then
  echo "ok   prune — photo copies kept to the newest few, others to eight"
  exit 0
fi
echo "FAIL prune — $photos photo copies and $art others left (want 3 and 8)"
exit 1
