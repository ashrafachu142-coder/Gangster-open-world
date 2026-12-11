extends SceneTree
## Headless audit for the staged Male Adult 04 VRM.
## Run after Godot has imported the project:
## godot --headless --path . --script res://tools/inspect_male_adult_04_vrm.gd

const MODEL_PATH := "res://assets/models/hero/male_adult_04.vrm"
const REPORT_PATH := "user://male_adult_04_vrm_audit.txt"
const REQUIRED_BONE_GROUPS := {
    "hips": ["hips", "pelvis"],
    "spine": ["spine"],
    "head": ["head"],
    "left_upper_arm": ["leftupperarm", "upperarm_l", "l_upperarm", "biplupperarm"],
    "right_upper_arm": ["rightupperarm", "upperarm_r", "r_upperarm", "biprupperarm"],
    "left_hand": ["lefthand", "hand_l", "l_hand", "biplhand"],
    "right_hand": ["righthand", "hand_r", "r_hand", "biprhand"],
    "left_upper_leg": ["leftupperleg", "leftupleg", "thigh_l", "l_thigh", "biplupperleg"],
    "right_upper_leg": ["rightupperleg", "rightupleg", "thigh_r", "r_thigh", "biprupperleg"],
    "left_foot": ["leftfoot", "foot_l", "l_foot", "biplfoot"],
    "right_foot": ["rightfoot", "foot_r", "r_foot", "biprfoot"]
}

func _initialize() -> void:
    call_deferred("_run_audit")

func _run_audit() -> void:
    var lines: Array[String] = []
    lines.append("MALE ADULT 04 VRM IMPORT AUDIT")
    lines.append("Resource: " + MODEL_PATH)
    var resource := ResourceLoader.load(MODEL_PATH)
    if resource == null:
        _finish(lines, false, "FAIL: VRM resource could not be loaded. Import it once in Godot Editor first.")
        return
    lines.append("Resource class: " + resource.get_class())
    var instance: Node = null
    if resource is PackedScene:
        instance = (resource as PackedScene).instantiate()
    elif resource is Node:
        instance = (resource as Node).duplicate()
    else:
        _finish(lines, false, "FAIL: imported VRM did not resolve to a PackedScene/Node.")
        return
    if instance == null:
        _finish(lines, false, "FAIL: could not instantiate imported VRM.")
        return
    root.add_child(instance)
    var skeletons: Array[Skeleton3D] = []
    var players: Array[AnimationPlayer] = []
    _collect(instance, skeletons, players)
    lines.append("Skeleton3D count: " + str(skeletons.size()))
    lines.append("AnimationPlayer count: " + str(players.size()))
    if skeletons.is_empty():
        _finish(lines, false, "FAIL: no Skeleton3D found in imported model.")
        instance.queue_free()
        return
    var all_names: Array[String] = []
    for skeleton in skeletons:
        lines.append("Skeleton: " + str(skeleton.get_path()) + " | bones=" + str(skeleton.get_bone_count()))
        for index in range(skeleton.get_bone_count()):
            var bone_name := String(skeleton.get_bone_name(index))
            all_names.append(bone_name)
            lines.append("  [" + str(index) + "] " + bone_name + " | parent=" + str(skeleton.get_bone_parent(index)))
    var normalized: Array[String] = []
    for bone_name in all_names:
        normalized.append(_normalize(bone_name))
    var missing: Array[String] = []
    for group_name in REQUIRED_BONE_GROUPS:
        var found := false
        for alias in REQUIRED_BONE_GROUPS[group_name]:
            for bone_name in normalized:
                if bone_name.contains(_normalize(alias)):
                    found = true
                    break
            if found:
                break
        if not found:
            missing.append(group_name)
    lines.append("Required humanoid groups missing: " + (str(missing) if not missing.is_empty() else "none"))
    for player in players:
        lines.append("AnimationPlayer: " + str(player.get_path()))
        for library_name in player.get_animation_library_list():
            var library := player.get_animation_library(library_name)
            if library != null:
                lines.append("  Library " + String(library_name) + ": " + ", ".join(library.get_animation_list()))
    var passed := missing.is_empty()
    _finish(lines, passed, "PASS: basic skeleton audit only. This does NOT verify animation retargeting, proportions, materials, or Android runtime.")
    instance.queue_free()

func _collect(node: Node, skeletons: Array[Skeleton3D], players: Array[AnimationPlayer]) -> void:
    if node is Skeleton3D:
        skeletons.append(node as Skeleton3D)
    if node is AnimationPlayer:
        players.append(node as AnimationPlayer)
    for child in node.get_children():
        _collect(child, skeletons, players)

func _normalize(value: String) -> String:
    var out := value.to_lower()
    out = out.replace(" ", "").replace("_", "").replace("-", "").replace(".", "")
    return out

func _finish(lines: Array[String], passed: bool, status: String) -> void:
    lines.append(status)
    var report := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
    if report != null:
        for line in lines:
            report.store_line(line)
        report.close()
    for line in lines:
        print(line)
    print("Audit report: " + REPORT_PATH)
    quit(0 if passed else 1)
