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

PROJECT="$ROOT/project.godot"
python - "$PROJECT" "$TMP/project.godot.updated" <<'PY'
import re, sys
source, target = sys.argv[1:3]
with open(source, encoding="utf-8") as f:
    lines = f.read().splitlines()
section_start = next((i for i, line in enumerate(lines) if line.strip() == "[editor_plugins]"), None)
plugins = [
    "res://addons/vrm/plugin.cfg",
    "res://addons/Godot-MToon-Shader/plugin.cfg",
]
if section_start is None:
    lines.extend(["", "[editor_plugins]", 'enabled=PackedStringArray("res://addons/retarget_ci/plugin.cfg", "res://addons/vrm/plugin.cfg", "res://addons/Godot-MToon-Shader/plugin.cfg")'])
else:
    section_end = next((i for i in range(section_start + 1, len(lines)) if lines[i].startswith("[")), len(lines))
    enabled_index = next((i for i in range(section_start + 1, section_end) if lines[i].lstrip().startswith("enabled=")), None)
    if enabled_index is None:
        values = []
        lines.insert(section_end, 'enabled=PackedStringArray("res://addons/vrm/plugin.cfg", "res://addons/Godot-MToon-Shader/plugin.cfg")')
    else:
        match = re.fullmatch(r'\s*enabled\s*=\s*PackedStringArray\((.*)\)\s*', lines[enabled_index])
        if not match:
            raise SystemExit("Unsupported editor_plugins enabled syntax; refusing to alter project.godot.")
        values = re.findall(r'"((?:\\.|[^"\\])*)"', match.group(1))
        if len(values) != len(re.findall(r'"', match.group(1))) // 2:
            raise SystemExit("Could not safely parse existing plugin list; refusing to alter project.godot.")
        for plugin in plugins:
            if plugin not in values:
                values.append(plugin)
        lines[enabled_index] = "enabled=PackedStringArray(" + ", ".join('"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"' for v in values) + ")"
with open(target, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(lines) + "\n")
PY

mkdir -p "$ROOT/assets/models/hero" "$ROOT/addons"
cp "$VRM_FILE" "$ROOT/assets/models/hero/male_adult_04.vrm"
cp "$LICENCE_FILE" "$ROOT/assets/models/hero/MALE_ADULT_04_LICENSE.txt"
cp -R "$ADDON_ROOT/addons/vrm" "$ROOT/addons/vrm"
cp -R "$ADDON_ROOT/addons/Godot-MToon-Shader" "$ROOT/addons/Godot-MToon-Shader"
cp "$TMP/project.godot.updated" "$PROJECT"

echo "VRM and importer staged. Existing hero scene/controller/camera were preserved."
echo "Existing enabled plugins were retained; VRM importer plugins were added."
echo "Next: import in Godot 4.7.x, run tools/inspect_male_adult_04_vrm.gd, then create/test VRM-specific idle, walk, run and jump retargeting before switching scenes."
