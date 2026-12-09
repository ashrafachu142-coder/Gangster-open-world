@tool
extends EditorScript

const ANIMATIONS = [
    "res://assets/animations/mixamo/Idle.fbx",
    "res://assets/animations/mixamo/Start Walking.fbx",
    "res://assets/animations/mixamo/Walking.fbx",
    "res://assets/animations/mixamo/Running.fbx",
    "res://assets/animations/mixamo/Jumping.fbx"
]

var report := ""

func _run() -> void:
    report = "NALLUR SYNDICATE - RETARGET AUDIT\n"
    var scene = load("res://scenes/player.tscn")
    if scene == null:
        push_error("Player scene not found")
        return

    var hero = scene.instantiate()
    report += "\n--- HERO ---\n"
    _scan(hero)
    hero.free()

    for path in ANIMATIONS:
        report += "\n--- " + path + " ---\n"
        var packed = load(path)
        if packed == null:
            report += "LOAD FAILED\n"
            continue
        var instance = packed.instantiate()
        _scan(instance)
        instance.free()

    var file = FileAccess.open("res://mixamo_retarget_audit.txt", FileAccess.WRITE)
    if file:
        file.store_string(report)
        file.close()
        print("AUDIT CREATED: mixamo_retarget_audit.txt")

func _scan(node: Node) -> void:
    if node is Skeleton3D:
        report += "\nSKELETON: " + str(node.name) + "\n"
        for i in range(node.get_bone_count()):
            report += str(i) + ": " + node.get_bone_name(i)
            report += " parent=" + str(node.get_bone_parent(i)) + "\n"

    if node is AnimationPlayer:
        report += "\nANIMATION PLAYER: " + str(node.name) + "\n"
        for clip in node.get_animation_list():
            var anim = node.get_animation(clip)
            report += "CLIP: " + str(clip) + "\n"
            for i in range(anim.get_track_count()):
                report += "TRACK: " + str(anim.track_get_path(i)) + "\n"

    for child in node.get_children():
        _scan(child)
