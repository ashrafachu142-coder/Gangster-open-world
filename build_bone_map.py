from pathlib import Path
from pygltflib import GLTF2
import json, re

hero_path = Path("assets/models/candidates/realistic-man-test.glb")
anim_dir = Path("assets/animations/mixamo")

gltf = GLTF2().load(str(hero_path))
hero_names = {
    node.name for node in (gltf.nodes or [])
    if node.name
}

pairs = {
    "Hips": "root.x",
    "Spine": "spine_01.x",
    "Spine1": "spine_02.x",
    "Spine2": "spine_03.x",
    "Neck": "neck.x",
    "Head": "head.x",
    "LeftShoulder": "shoulder.l",
    "LeftArm": "arm_stretch.l",
    "LeftForeArm": "forearm_stretch.l",
    "LeftHand": "hand.l",
    "RightShoulder": "shoulder.r",
    "RightArm": "arm_stretch.r",
    "RightForeArm": "forearm_stretch.r",
    "RightHand": "hand.r",
    "LeftUpLeg": "thigh_stretch.l",
    "LeftLeg": "leg_stretch.l",
    "LeftFoot": "foot.l",
    "LeftToeBase": "toes_01.l",
    "RightUpLeg": "thigh_stretch.r",
    "RightLeg": "leg_stretch.r",
    "RightFoot": "foot.r",
    "RightToeBase": "toes_01.r",
}

animations = {}
for file in sorted(anim_dir.glob("*.fbx")):
    data = file.read_bytes()
    found = set(
        x.decode("utf-8", "ignore")
        for x in re.findall(rb"mixamorig:[A-Za-z0-9_]+", data)
    )
    animations[file.name] = {
        "mixamo_bones_found": len(found),
        "has_hips": "mixamorig:Hips" in found,
        "has_spine": "mixamorig:Spine" in found,
    }

result = {
    "hero": str(hero_path),
    "hero_skeleton_nodes": len(hero_names),
    "mapping": [
        {
            "mixamo": "mixamorig:" + source,
            "hero": target,
            "hero_bone_verified": target in hero_names
        }
        for source, target in pairs.items()
    ],
    "animations": animations,
}

Path("mixamo_retarget_map.json").write_text(
    json.dumps(result, indent=2), encoding="utf-8"
)

verified = sum(x["hero_bone_verified"] for x in result["mapping"])
print(f"Mapping generated: {verified}/{len(pairs)} hero bones verified")
print("Animation files:", len(animations))
print("Saved: mixamo_retarget_map.json")
for item in result["mapping"]:
    status = "OK" if item["hero_bone_verified"] else "CHECK"
    print(f"{status}: {item['mixamo']} -> {item['hero']}")
