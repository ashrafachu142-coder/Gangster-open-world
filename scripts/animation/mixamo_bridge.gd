extends Node
class_name MixamoBridge
## Stable animation contract for Nallur Syndicate.
## Loads the project's baked transition/jump clips, then replaces idle/walk/run
## with the supplied Male Adult 04 native GLB clips after bone-path validation.

@export_node_path("Node3D") var hero_path: NodePath = NodePath("../HeroModel")
const LIBRARY_PATH := "res://animations/player_humanoid.tres"
const LIBRARY_NAME := "humanoid"
const CLIP_KEYS := ["idle", "start_walk", "walk", "run", "jump"]
const MA04_ANIM_DIR := "res://assets/models/candidates/male_adult_04_godot_compatible/animations/"
const MA04_CLIPS := {
	"idle": "m_idle_neutral_01.glb",
	"walk": "m_walk_neutral_01.glb",
	"run": "m_run_neutral_01.glb"
}

var animation_player: AnimationPlayer
var native_library: AnimationLibrary
var current_clip := ""
var hero_root: Node3D
var _ready_ok := false
var _target_skeleton: Skeleton3D
var _target_skeleton_path: NodePath

func _ready() -> void:
	hero_root = get_node_or_null(hero_path) as Node3D
	if hero_root == null:
		push_error("ANIMATION BRIDGE: hero_path '%s' does not resolve to a Node3D." % hero_path)
		return

	_target_skeleton = _find_skeleton(hero_root)
	if _target_skeleton == null:
		push_error("ANIMATION BRIDGE: HeroModel has no Skeleton3D.")
		return
	_target_skeleton_path = hero_root.get_path_to(_target_skeleton)

	animation_player = AnimationPlayer.new()
	animation_player.name = "StableAnimationPlayer"
	add_child(animation_player)
	animation_player.root_node = animation_player.get_path_to(hero_root)

	var baked := load(LIBRARY_PATH) as AnimationLibrary
	if baked == null:
		push_error("ANIMATION BRIDGE: cannot load %s" % LIBRARY_PATH)
		return
	native_library = baked.duplicate(true) as AnimationLibrary
	if native_library == null:
		push_error("ANIMATION BRIDGE: failed to duplicate baked library.")
		return

	for clip in CLIP_KEYS:
		if not native_library.has_animation(clip):
			push_error("ANIMATION BRIDGE: required baked clip '%s' missing." % clip)
			return
		var anim := native_library.get_animation(clip)
		if anim == null or anim.get_track_count() == 0:
			push_error("ANIMATION BRIDGE: baked clip '%s' has no tracks." % clip)
			return

	# Native idle/walk/run are grafted only after exact target-bone validation.
	for stable_name in MA04_CLIPS:
		var native_anim := _load_male_adult_clip(MA04_CLIPS[stable_name])
		if native_anim == null:
			push_warning("ANIMATION BRIDGE: keeping baked '%s'; native clip failed validation." % stable_name)
			continue
		native_library.remove_animation(stable_name)
		var add_err := native_library.add_animation(stable_name, native_anim)
		if add_err != OK:
			push_error("ANIMATION BRIDGE: could not install native '%s' (error %d)." % [stable_name, add_err])
			return
		print("ANIMATION BRIDGE: native Male Adult 04 '%s' installed; bone tracks=%d" % [stable_name, native_anim.get_track_count()])

	var err := animation_player.add_animation_library(LIBRARY_NAME, native_library)
	if err != OK:
		push_error("ANIMATION BRIDGE: AnimationLibrary attach failed (error %d)." % err)
		return

	_ready_ok = true
	print("ANIMATION BRIDGE READY | hero=", hero_root.get_path(),
		" | skeleton=", _target_skeleton.get_path(),
		" | stable clips=", CLIP_KEYS,
		" | native overrides=", MA04_CLIPS.keys())


func _load_male_adult_clip(file_name: String) -> Animation:
	var packed := load(MA04_ANIM_DIR + file_name) as PackedScene
	if packed == null:
		push_warning("ANIMATION BRIDGE: cannot load native animation scene: " + file_name)
		return null
	var instance := packed.instantiate()
	if instance == null:
		return null
	var source_player := _find_animation_player(instance)
	if source_player == null:
		instance.free()
		push_warning("ANIMATION BRIDGE: no AnimationPlayer in " + file_name)
		return null
	var source_name: StringName = ""
	for candidate in source_player.get_animation_list():
		source_name = candidate
		break
	if source_name == "":
		instance.free()
		return null
	var source := source_player.get_animation(source_name)
	if source == null:
		instance.free()
		return null
	var result := source.duplicate(true) as Animation
	instance.free()
	if result == null:
		return null

	var matched := 0
	for i in range(result.get_track_count() - 1, -1, -1):
		var track_path := String(result.track_get_path(i))
		var colon := track_path.find(":")
		if colon < 0:
			result.remove_track(i)
			continue
		var bone_name := track_path.substr(colon + 1)
		if _target_skeleton.find_bone(bone_name) < 0:
			result.remove_track(i)
			continue
		var track_type := result.track_get_type(i)
		if track_type not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D, Animation.TYPE_SCALE_3D]:
			result.remove_track(i)
			continue
		result.track_set_path(i, NodePath(String(_target_skeleton_path) + ":" + bone_name))
		matched += 1

	if matched < 8:
		push_warning("ANIMATION BRIDGE: %s matched only %d target bone tracks; rejecting." % [file_name, matched])
		return null
	result.loop_mode = Animation.LOOP_LINEAR
	print("ANIMATION BRIDGE: validated %s against target skeleton (%d bone tracks)." % [file_name, matched])
	return result


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func is_ready() -> bool:
	return _ready_ok and is_instance_valid(animation_player) and animation_player.has_animation_library(LIBRARY_NAME)


func _play(clip: String, blend: float = 0.18) -> bool:
	if not is_ready() or not native_library.has_animation(clip):
		return false
	var full_name := LIBRARY_NAME + "/" + clip
	if current_clip != clip or (not animation_player.is_playing() and clip != "jump"):
		animation_player.play(full_name, blend)
		current_clip = clip
	return true


func update_movement(speed: float, sprinting: bool, jumping: bool) -> bool:
	if not is_ready():
		return false

	if jumping:
		if current_clip != "jump":
			return _play("jump", 0.06)
		return true

	if current_clip == "jump":
		current_clip = ""

	if speed <= 0.28:
		return _play("idle", 0.20)

	if sprinting:
		if _play("run", 0.14):
			animation_player.speed_scale = clampf(speed / 7.2, 0.90, 1.12)
			return true
		return false

	if current_clip == "idle" and _play("start_walk", 0.16):
		return true
	if current_clip == "start_walk" and animation_player.is_playing():
		return true

	if _play("walk", 0.16):
		animation_player.speed_scale = clampf(speed / 4.4, 0.88, 1.12)
		return true
	return false
