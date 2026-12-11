#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

# Download and stage Male Adult 04 VRM + V-Sekai importer.
# Run from any directory: bash tools/install_male_adult_04_vrm.sh
# Optional: pass a previously downloaded ZIP as the first argument.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ZIP_PATH="${1:-}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

command -v unzip >/dev/null || { echo "Missing unzip. Install: pkg install unzip"; exit 2; }
command -v curl >/dev/null || { echo "Missing curl. Install: pkg install curl"; exit 2; }
command -v python >/dev/null || { echo "Missing Python. Install: pkg install python"; exit 2; }

if [[ -z "$ZIP_PATH" ]]; then
  echo "Finding the official Male Adult 04 VRM download..."
  python - "$TMP" <<'PY'
import sys, re, html, urllib.request
from html.parser import HTMLParser
from urllib.parse import urljoin
page = "https://shapeweld.com/free-vrm-models/rocketbox-male-adult-04"
class Parser(HTMLParser):
    def __init__(self):
        super().__init__(); self.links=[]; self.current=None
    def handle_starttag(self, tag, attrs):
        if tag == "a":
            self.current = [dict(attrs).get("href",""), ""]
    def handle_data(self, data):
        if self.current is not None: self.current[1] += data
    def handle_endtag(self, tag):
        if tag == "a" and self.current is not None:
            self.links.append(self.current); self.current=None
req=urllib.request.Request(page,headers={"User-Agent":"Mozilla/5.0"})
with urllib.request.urlopen(req,timeout=45) as r: body=r.read().decode("utf-8","replace")
p=Parser(); p.feed(body)
candidates=[]
for href,label in p.links:
    h=html.unescape(href).strip()
    l=" ".join(label.lower().split())
    if h and (".zip" in h.lower() or ("download" in l and ("licence" in l or "license" in l))):
        candidates.append(urljoin(page,h))
if not candidates:
    # Some page builds store the file URL in a data attribute or script JSON.
    patterns=[r'https?://[^"\'\\s<>]+\.zip(?:\?[^"\'\\s<>]*)?', r'["\']([^"\']+\.zip(?:\?[^"\']*)?)["\']']
    for pat in patterns:
        for m in re.findall(pat,body,re.I):
            candidates.append(urljoin(page,html.unescape(m)))
if not candidates:
    raise SystemExit("Could not locate the official ZIP link automatically. No project files were changed.")
print(candidates[0])
open(sys.argv[1]+"/asset-url.txt","w").write(candidates[0])
PY
  ASSET_URL="$(cat "$TMP/asset-url.txt")"
  curl -fL --retry 4 --retry-delay 2 "$ASSET_URL" -o "$TMP/male-adult-04.zip"
  ZIP_PATH="$TMP/male-adult-04.zip"
fi

[[ -f "$ZIP_PATH" ]] || { echo "ZIP not found: $ZIP_PATH"; exit 2; }
if [[ -e "$ROOT/assets/models/hero/male_adult_04.vrm" || -e "$ROOT/addons/vrm" || -e "$ROOT/addons/Godot-MToon-Shader" ]]; then
  echo "Target VRM/addon already exists. Nothing overwritten; inspect before retrying." >&2
  exit 6
fi

mkdir "$TMP/model"
unzip -q "$ZIP_PATH" -d "$TMP/model"
VRM_FILE="$(find "$TMP/model" -type f -iname '*.vrm' -print -quit)"
LICENCE_FILE="$(find "$TMP/model" -type f \( -iname 'LICENSE' -o -iname 'LICENCE' -o -iname '*license*.txt' -o -iname '*licence*.txt' -o -iname 'LICENSE.md' \) -print -quit)"
if [[ -z "$VRM_FILE" || -z "$LICENCE_FILE" ]]; then
  echo "ZIP must contain both .vrm and licence. No project files were changed." >&2
  exit 3
fi

echo "Downloading V-Sekai Godot VRM importer..."
curl -fL --retry 4 "https://codeload.github.com/V-Sekai/godot-vrm/zip/refs/heads/master" -o "$TMP/godot-vrm.zip"
mkdir "$TMP/addon"
unzip -q "$TMP/godot-vrm.zip" -d "$TMP/addon"
ADDON_ROOT="$(find "$TMP/addon" -mindepth 1 -maxdepth 1 -type d -name 'godot-vrm-*' -print -quit)"
[[ -d "$ADDON_ROOT/addons/vrm" && -d "$ADDON_ROOT/addons/Godot-MToon-Shader" ]] || {
  echo "Upstream archive missing expected importer folders. No project files were changed." >&2
  exit 4
}

mkdir -p "$ROOT/assets/models/hero" "$ROOT/addons"
cp "$VRM_FILE" "$ROOT/assets/models/hero/male_adult_04.vrm"
cp "$LICENCE_FILE" "$ROOT/assets/models/hero/MALE_ADULT_04_LICENSE.txt"
cp -R "$ADDON_ROOT/addons/vrm" "$ROOT/addons/vrm"
cp -R "$ADDON_ROOT/addons/Godot-MToon-Shader" "$ROOT/addons/Godot-MToon-Shader"

PROJECT="$ROOT/project.godot"
if ! grep -q '^\[editor_plugins\]' "$PROJECT"; then
  printf '\n[editor_plugins]\nenabled=PackedStringArray("res://addons/retarget_ci/plugin.cfg", "res://addons/vrm/plugin.cfg", "res://addons/Godot-MToon-Shader/plugin.cfg")\n' >> "$PROJECT"
elif grep -q '^enabled=PackedStringArray' "$PROJECT"; then
  sed -i 's#^enabled=PackedStringArray.*#enabled=PackedStringArray("res://addons/retarget_ci/plugin.cfg", "res://addons/vrm/plugin.cfg", "res://addons/Godot-MToon-Shader/plugin.cfg")#' "$PROJECT"
else
  echo "Cannot safely update editor_plugins in project.godot; stopping." >&2
  exit 5
fi

echo "VRM and importer staged. Existing hero scene/controller/camera were preserved."
echo "Next: import in Godot 4.7.x, inspect the imported skeleton, then create/test VRM-specific idle, walk, run and jump retargeting before switching scenes."
