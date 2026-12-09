extends Node
class_name MixamoBridge

@export var hero_path: NodePath = NodePath("../HeroModel")

const CLIPS = {
    "idle": "res://assets/animations/mixamo/Idle.fbx",
    "start_walk": "res://assets/animations/mixamo/Start Walking.fbx",
    "walk": "res://assets/animations/mixamo/Walking.fbx",
    "run": "res://assets/animations/mixamo/Running.fbx",
    "jump": "res://assets/animations/mixamo/Jumping.fbx"
}

const BONE_MAP = {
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
    "RightToeBase": "toes_01.r"
}

var target_skeleton: Skeleton3D
var animation_player: AnimationPlayer
var loaded_clips: Dictionary = {}
var current_clip := ""

func _ready() -> void:
    var hero = get_node_or_null(hero_path)
    if hero == null:
        push_error("MixamoBridge: HeroModel not found at " + str(hero_path))
        return

    target_skeleton = _find_skeleton(hero)
    if target_skeleton == null:
        push_error("MixamoBridge: hero Skeleton3D not found")
        return

    animation_player = AnimationPlayer.new()
    animation_player.name = "MixamoAnimationPlayer"
    add_child(animation_player)

    _load_clips()

func _find_skeleton(node: Node) -> Skeleton3D:
    if node is Skeleton3D:
        return node
    for child in node.get_children():
        var found = _find_skeleton(child)
        if found != null:
            return found
    return null

func _find_animation_player(node: Node) -> AnimationPlayer:
    if node is AnimationPlayer:
        return node
    for child in node.get_children():
        var found = _find_animation_player(child)
        if found != null:
            return found
    return null

func _load_clips() -> void:
    for clip_name in CLIPS:
        var packed = load(CLIPS[clip_name]) as PackedScene
        if packed == null:
            push_warning("MixamoBridge: cannot load " + CLIPS[clip_name])
            continue

        var instance = packed.instantiate()
        add_child(instance)

        var source_player = _find_animation_player(instance)
        if source_player == null:
            push_warning("No AnimationPlayer found in " + clip_name)
            instance.queue_free()
            continue

        var source_library = source_player.get_animation_library("")
        if source_library == null:
            push_warning("No default animation library in " + clip_name)
            instance.queue_free()
            continue

        for anim_name in source_library.get_animation_list():
            var original = source_library.get_animation(anim_name)
            var converted = _retarget_tracks(original)

            if converted == null:
                continue

            var final_name = clip_name
            if animation_player.has_animation(final_name):
                final_name += "_" + str(anim_name)

            animation_player.add_animation_library("", _get_library())
            _get_library().add_animation(final_name, converted)
            loaded_clips[clip_name] = final_name

        instance.queue_free()

    print("Mixamo clips available: ", loaded_clips.keys())

func _get_library() -> AnimationLibrary:
    var lib = animation_player.get_animation_library("")
    if lib == null:
        lib = AnimationLibrary.new()
        animation_player.add_animation_library("", lib)
    return lib

func _retarget_tracks(source: Animation) -> Animation:
    var result = source.duplicate(true) as Animation
    var target_path = get_path_to(target_skeleton)

    var converted_count := 0

    for i in range(result.get_track_count()):
        var path_text = str(result.track_get_path(i))
        var bone_name := ""

        # Identify the source Mixamo bone in the track path.
        for source_name in BONE_MAP:
            if path_text.ends_with(":" + source_name) \
            or path_text.ends_with(":mixamorig:" + source_name):
                bone_name = source_name
                break

        if bone_name == "":
            continue

        var target_bone = BONE_MAP[bone_name]
        var bone_index = target_skeleton.find_bone(target_bone)

        if bone_index < 0:
            continue

        result.track_set_path(
            i,
            NodePath(str(target_path) + ":" + target_bone)
        )
        converted_count += 1

    if converted_count == 0:
        push_warning("Clip had no recognized retargetable bone tracks")
        return null

    print("Retargeted tracks: ", converted_count)
    return result

func play_clip(clip_name: String) -> bool:
    if not loaded_clips.has(clip_name):
        push_warning("Clip unavailable: " + clip_name)
        return false

    var anim = loaded_clips[clip_name]
    animation_player.play(anim)
    current_clip = clip_name
    return true

func update_movement(speed: float, sprinting: bool, jumping: bool) -> void:
    if jumping:
        play_clip("jump")
    elif speed < 0.15:
        play_clip("idle")
    elif sprinting:
        play_clip("run")
    else:
        play_clip("walk")
