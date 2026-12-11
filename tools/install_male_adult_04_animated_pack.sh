#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

# Safely stage the separate Male Adult 04 animated GLB pack.
# Usage: bash tools/install_male_adult_04_animated_pack.sh /path/to/complete-pack.zip
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ZIP_PATH="${1:-}"
DEST="$ROOT/assets/models/candidates/male_adult_04_animated_pack"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if [[ -z "$ZIP_PATH" || ! -f "$ZIP_PATH" ]]; then
  echo "Usage: bash tools/install_male_adult_04_animated_pack.sh /path/to/complete-pack.zip" >&2
  exit 2
fi
command -v unzip >/dev/null || { echo "Install unzip: pkg install unzip"; exit 2; }
command -v find >/dev/null || exit 2

# Reject unsafe archive paths before extraction.
while IFS= read -r entry; do
  case "$entry" in
    /*|../*|*/../*|*/..) echo "Unsafe ZIP path: $entry"; exit 3 ;;
  esac
done < <(unzip -Z1 "$ZIP_PATH")

mkdir "$TMP/unpacked"
unzip -q "$ZIP_PATH" -d "$TMP/unpacked"

GLB_COUNT="$(find "$TMP/unpacked" -type f -iname '*.glb' | wc -l | tr -d ' ')"
LICENCE="$(find "$TMP/unpacked" -type f \( -iname 'LICENSE' -o -iname 'LICENCE' -o -iname '*license*.txt' -o -iname '*licence*.txt' -o -iname 'LICENSE.md' -o -iname 'LICENCE.md' \) -print -quit)"
if [[ "$GLB_COUNT" -lt 1 || -z "$LICENCE" ]]; then
  echo "Pack must contain at least one GLB and a licence file. Nothing was copied." >&2
  exit 4
fi
if [[ -e "$DEST" ]]; then
  echo "Destination already exists; refusing to overwrite: $DEST" >&2
  exit 5
fi

mkdir -p "$(dirname "$DEST")"
cp -R "$TMP/unpacked" "$DEST"
echo "Staged $GLB_COUNT GLB file(s) at: $DEST"
echo "Licence included: ${LICENCE#"$TMP/unpacked"/}"
echo "No player scene, controller, camera, or current hero files were changed."
echo "Next: run godot --headless --path . --script res://tools/audit_male_adult_04_pack.gd"
