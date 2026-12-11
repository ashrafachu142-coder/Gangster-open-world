#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

# Stage Male Adult 04 VRM and the V-Sekai importer without replacing the live hero.
# Usage: bash tools/install_male_adult_04_vrm.sh /path/to/rocketbox-male-adult-04.zip

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ZIP_PATH="${1:-}"
if [[ -z "$ZIP_PATH" || ! -f "$ZIP_PATH" ]]; then
  echo "Usage: bash tools/install_male_adult_04_vrm.sh /path/to/Male-Adult-04.zip" >&2
  exit 2
fi
command -v unzip >/dev/null || { echo "Missing unzip. Install with: pkg install unzip"; exit 2; }
command -v curl >/dev/null || { echo "Missing curl. Install with: pkg install curl"; exit 2; }
command -v git >/dev/null || { echo "Missing git. Install with: pkg install git"; exit 2; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$ROOT/assets/models/hero"

unzip -q "$ZIP_PATH" -d "$TMP/model"
VRM_FILE="$(find "$TMP/model" -type f -iname '*.vrm' -print -quit)"
LICENCE_FILE="$(find "$TMP/model" -type f \( -iname 'LICENSE' -o -iname 'LICENCE' -o -iname '*license*.txt' -o -iname '*licence*.txt' \) -print -quit)"
if [[ -z "$VRM_FILE" ]]; then
  echo "No .vrm file found in the supplied ZIP. Nothing was changed." >&2
  exit 3
fi
if [[ -z "$LICENCE_FILE" ]]; then
  echo "No licence file found in the supplied ZIP. Keep the original ZIP and resolve its licence before installation." >&2
  exit 3
fi

cp "$VRM_FILE" "$ROOT/assets/models/hero/male_adult_04.vrm"
cp "$LICENCE_FILE" "$ROOT/assets/models/hero/MALE_ADULT_04_LICENSE.txt"

# Download the upstream importer source. The required addon folder names are fixed by its metadata.
curl -fL --retry 3 "https://codeload.github.com/V-Sekai/godot-vrm/zip/refs/heads/master" -o "$TMP/godot-vrm.zip"
mkdir "$TMP/addon"
unzip -q "$TMP/godot-vrm.zip" -d "$TMP/addon"
ADDON_ROOT="$(find "$TMP/addon" -mindepth 1 -maxdepth 1 -type d -name 'godot-vrm-*' -print -quit)"
[[ -d "$ADDON_ROOT/addons/vrm" && -d "$ADDON_ROOT/addons/Godot-MToon-Shader" ]] || {
  echo "Upstream archive did not contain the expected VRM/MToon addon folders." >&2
  exit 4
}
mkdir -p "$ROOT/addons"
rm -rf "$ROOT/addons/vrm" "$ROOT/addons/Godot-MToon-Shader"
cp -R "$ADDON_ROOT/addons/vrm" "$ROOT/addons/vrm"
cp -R "$ADDON_ROOT/addons/Godot-MToon-Shader" "$ROOT/addons/Godot-MToon-Shader"

PROJECT="$ROOT/project.godot"
if ! grep -q '^\[editor_plugins\]' "$PROJECT"; then
  printf '\n[editor_plugins]\nenabled=PackedStringArray("res://addons/retarget_ci/plugin.cfg", "res://addons/vrm/plugin.cfg", "res://addons/Godot-MToon-Shader/plugin.cfg")\n' >> "$PROJECT"
elif grep -q '^enabled=PackedStringArray' "$PROJECT"; then
  sed -i 's#^enabled=PackedStringArray.*#enabled=PackedStringArray("res://addons/retarget_ci/plugin.cfg", "res://addons/vrm/plugin.cfg", "res://addons/Godot-MToon-Shader/plugin.cfg")#' "$PROJECT"
else
  echo "Could not safely update [editor_plugins] in project.godot; inspect it manually." >&2
  exit 5
fi

echo "VRM STAGED:"
echo "  assets/models/hero/male_adult_04.vrm"
echo "  assets/models/hero/MALE_ADULT_04_LICENSE.txt"
echo "  addons/vrm/"
echo "  addons/Godot-MToon-Shader/"
echo
echo "IMPORTANT: The live player scene was NOT switched. Import the project, inspect the VRM skeleton and scale, then build and validate a dedicated retargeted animation library before replacing HeroModel."
