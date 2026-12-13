extends Node
class_name MixamoBridge

@export_node_path("Node3D") var hero_path: NodePath = NodePath("../HeroModel")

const LIBRARY_PATH := "res://animations/player_humanoid_male04_native_clean.tres"
const LIBRARY_NAME := "humanoid"
const CLIP_KEYS := ["idle", "walk", "run"]

var animation_player: AnimationPlayer
var native_library: AnimationLibrary
var current_clip := ""
var hero_root: Node3D
var _ready_ok := false

func _ready() -> void:
    hero_root = get_node_or_null(hero_path) as Node3D
    if hero_root == null:
        push_error("BRIDGE: HeroModel not found.")
        return

    var skeleton := _find_skeleton(hero_root)
    if skeleton == null:
        push_error("BRIDGE: Skeleton3D not found.")
        return

    native_library = load(LIBRARY_PATH) as AnimationLibrary
    if native_library == null:
        push_error("BRIDGE: Cannot load clean native library.")
        return

    for clip in CLIP_KEYS:
        if not native_library.has_animation(clip):
            push_error("BRIDGE: Missing native clip: " + clip)
            return

        var anim := native_library.get_animation(clip)
        if anim == null or anim.get_track_count() == 0:
            push_error("BRIDGE: Empty native clip: " + clip)
            return

        for i in range(anim.get_track_count()):
            var path := anim.track_get_path(i)
            if path.get_subname_count() == 0:
                continue
            var bone_name := String(path.get_subname(0))
            if skeleton.find_bone(bone_name) < 0:
                push_error("BRIDGE: Invalid bone in " + clip + ": " + bone_name)
                return

    animation_player = AnimationPlayer.new()
    animation_player.name = "RetargetedHumanoidPlayer"
    add_child(animation_player)
    animation_player.root_node = animation_player.get_path_to(hero_root)

    var err := animation_player.add_animation_library(
        LIBRARY_NAME, native_library
    )
    if err != OK:
        push_error("BRIDGE: Library attachment failed: %d" % err)
        return

    _ready_ok = true
    print("NATIVE MALE04 BRIDGE READY")
    print("HERO: ", hero_root.get_path())
    print("SKELETON BONES: ", skeleton.get_bone_count())
    print("CLIPS: ", CLIP_KEYS)

func is_ready() -> bool:
    return (
        _ready_ok
        and is_instance_valid(animation_player)
        and animation_player.has_animation_library(LIBRARY_NAME)
    )

func _play(clip: String, blend: float = 0.18) -> bool:
    if not is_ready() or not native_library.has_animation(clip):
        return false

    if current_clip != clip or not animation_player.is_playing():
        animation_player.play(LIBRARY_NAME + "/" + clip, blend)
        current_clip = clip

    return true

func update_movement(
    speed: float,
    sprinting: bool,
    jumping: bool
) -> bool:
    if not is_ready():
        return false

    # Keep the current valid animation during the physics jump.
    # Jump velocity and gravity remain controlled by player.gd.
    if jumping:
        if current_clip == "":
            return _play("idle", 0.08)
        return true

    if speed <= 0.28:
        animation_player.speed_scale = 1.0
        return _play("idle", 0.20)

    if sprinting:
        if _play("run", 0.14):
            animation_player.speed_scale = clampf(
                speed / 7.2, 0.90, 1.12
            )
            return true
        return false

    if _play("walk", 0.16):
        animation_player.speed_scale = clampf(
            speed / 4.4, 0.88, 1.12
        )
        return true

    return false

func _find_skeleton(node: Node) -> Skeleton3D:
    if node is Skeleton3D:
        return node as Skeleton3D

    for child in node.get_children():
        var found := _find_skeleton(child)
        if found != null:
            return found

    return null
