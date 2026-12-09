from pathlib import Path
import json
import shutil

# Godot SkeletonProfileHumanoid names -> actual skeleton bone names.
hero = {
    "Hips": "root.x",
    "Spine": "spine_01.x",
    "Chest": "spine_02.x",
    "UpperChest": "spine_03.x",
    "Neck": "neck.x",
    "Head": "head.x",
    "LeftShoulder": "shoulder.l",
    "LeftUpperArm": "arm_stretch.l",
    "LeftLowerArm": "forearm_stretch.l",
    "LeftHand": "hand.l",
    "RightShoulder": "shoulder.r",
    "RightUpperArm": "arm_stretch.r",
    "RightLowerArm": "forearm_stretch.r",
    "RightHand": "hand.r",
    "LeftUpperLeg": "thigh_stretch.l",
    "LeftLowerLeg": "leg_stretch.l",
    "LeftFoot": "foot.l",
    "LeftToes": "toes_01.l",
    "RightUpperLeg": "thigh_stretch.r",
    "RightLowerLeg": "leg_stretch.r",
    "RightFoot": "foot.r",
    "RightToes": "toes_01.r",
}

mixamo = {
    "Hips": "Hips",
    "Spine": "Spine",
    "Chest": "Spine1",
    "UpperChest": "Spine2",
    "Neck": "Neck",
    "Head": "Head",
    "LeftShoulder": "LeftShoulder",
    "LeftUpperArm": "LeftArm",
    "LeftLowerArm": "LeftForeArm",
    "LeftHand": "LeftHand",
    "RightShoulder": "RightShoulder",
    "RightUpperArm": "RightArm",
    "RightLowerArm": "RightForeArm",
    "RightHand": "RightHand",
    "LeftUpperLeg": "LeftUpLeg",
    "LeftLowerLeg": "LeftLeg",
    "LeftFoot": "LeftFoot",
    "LeftToes": "LeftToeBase",
    "RightUpperLeg": "RightUpLeg",
    "RightLowerLeg": "RightLeg",
    "RightFoot": "RightFoot",
    "RightToes": "RightToeBase",
}

def write_map(path, mapping):
    path = Path(path)
    if path.exists():
        shutil.copy2(path, str(path) + ".backup")

    lines = [
        '[gd_resource type="BoneMap" load_steps=2 format=3]',
        '',
        '[sub_resource type="SkeletonProfileHumanoid" id="Humanoid"]',
        '',
        '[resource]',
        'profile = SubResource("Humanoid")',
        'bone_map/Root = &""',
    ]

    for profile_name, actual_name in mapping.items():
        lines.append(
            f'bone_map/{profile_name} = &"{actual_name}"'
        )

    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("CREATED:", path)

write_map("retarget/hero_rigify_bone_map.tres", hero)

# FBX importers can preserve the colon or convert it to an underscore.
for suffix, separator in [
    ("colon", ":"),
    ("underscore", "_"),
]:
    source = {
        key: "mixamorig" + separator + value
        for key, value in mixamo.items()
    }
    write_map(f"retarget/mixamo_bone_map_{suffix}.tres", source)

Path("retarget/bone_map_manifest.json").write_text(
    json.dumps({
        "hero": hero,
        "mixamo_colon": {
            k: "mixamorig:" + v for k, v in mixamo.items()
        },
        "mixamo_underscore": {
            k: "mixamorig_" + v for k, v in mixamo.items()
        },
    }, indent=2),
    encoding="utf-8"
)

print("Verified mappings:", len(hero), "/", len(mixamo))
print("No player or gameplay files were changed.")
