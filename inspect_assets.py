from pathlib import Path
import re
from pygltflib import GLTF2

root = Path(".")
out = ["NALLUR SYNDICATE - TERMUX ASSET AUDIT\n"]

# Inspect hero GLB
hero = root / "assets/models/candidates/realistic-man-test.glb"
out.append("\n===== HERO GLB =====\n")

if hero.exists():
    try:
        gltf = GLTF2().load(str(hero))
        nodes = gltf.nodes or []
        skins = gltf.skins or []
        for si, skin in enumerate(skins):
            out.append(f"\nSKIN {si}: {skin.name}\n")
            joints = set(skin.joints or [])
            for index in joints:
                node = nodes[index]
                out.append(f"JOINT {index}: {node.name}\n")
                out.append(f"  PARENT: " + ", ".join(
                    str(i) for i, n in enumerate(nodes)
                    if index in (n.children or [])
                ) + "\n")
        out.append(f"\nTOTAL NODES: {len(nodes)}\n")
        out.append(f"TOTAL SKINS: {len(skins)}\n")
    except Exception as e:
        out.append(f"GLB ERROR: {e}\n")
else:
    out.append(f"NOT FOUND: {hero}\n")

# Inspect Mixamo FBX files
folder = root / "assets/animations/mixamo"
for path in sorted(folder.glob("*.fbx")):
    out.append(f"\n===== {path.name} =====\n")
    data = path.read_bytes()
    out.append(f"SIZE: {len(data)} bytes\n")
    out.append("FORMAT: " + ("ASCII" if data.startswith(b"; FBX") else "BINARY/OTHER") + "\n")

    strings = re.findall(rb"[\x20-\x7e]{4,}", data)
    names = []
    for item in strings:
        s = item.decode("utf-8", "ignore")
        if ("mixamorig" in s or "AnimationStack" in s
                or "AnimationCurve" in s or "Model::" in s):
            if s not in names:
                names.append(s)
    out.append("SKELETON / ANIMATION STRINGS:\n")
    out.extend("  " + n + "\n" for n in names[:300])

    if data.startswith(b"; FBX"):
        text = data.decode("utf-8", "ignore")
        models = re.findall(r'Model: \d+, "Model::([^"]+)"', text)
        out.append("MODEL NODES:\n")
        out.extend("  " + n + "\n" for n in models)
        connections = re.findall(r'C: "OO",(\d+),(\d+)', text)
        out.append(f"OBJECT CONNECTIONS: {len(connections)}\n")

report = root / "mixamo_retarget_audit.txt"
report.write_text("".join(out), encoding="utf-8")
print(f"\nAUDIT CREATED: {report.resolve()}")
print(f"REPORT SIZE: {report.stat().st_size} bytes")
