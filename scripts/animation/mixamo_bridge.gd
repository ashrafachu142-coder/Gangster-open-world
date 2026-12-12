extends Node
class_name MixamoBridge
## Stable animation contract for Nallur Syndicate.
## The animation library is independent of the visual character scene.
## Character replacement must not edit this bridge or its clip library.
## New characters must be humanoid-compatible with this baked skeleton track contract.

@export_node_path("Node3D") var hero_path: NodePath = NodePath("../HeroModel")
const LIBRARY_PATH := "res://animations/player_humanoid.tres"
const LIBRARY_NAME := "humanoid"
const CLIP_KEYS := ["idle", "start_walk", "walk", "run", "jump"]

var animation_player: AnimationPlayer
var native_library: AnimationLibrary
var current_clip := ""
var hero_root: Node3D
var _ready_ok := false
var _walk_transition_pending := false
var _walk_speed := 3.5


func _ready() -> void:
	hero_root = get_node_or_null(hero_path) as Node3D
	if hero_root == null:
		push_error("ANIMATION BRIDGE: hero_path '%s' does not resolve to a Node3D. Animation remains disabled." % hero_path)
		return

	animation_player = AnimationPlayer.new()
	animation_player.name = "StableAnimationPlayer"
	add_child(animation_player)
	# Calculate the path from AnimationPlayer to the selected visual root instead
	# of hard-coding hierarchy depth. This survives Player/Bridge scene nesting.
	animation_player.root_node = animation_player.get_path_to(hero_root)
	animation_player.animation_finished.connect(_on_animation_finished)

	native_library = load(LIBRARY_PATH) as AnimationLibrary
	if native_library == null:
		push_error("ANIMATION BRIDGE: cannot load %s" % LIBRARY_PATH)
		return

	for clip in CLIP_KEYS:
		if not native_library.has_animation(clip):
			push_error("ANIMATION BRIDGE: required stable clip '%s' missing from %s" % [clip, LIBRARY_PATH])
			return
		var anim := native_library.get_animation(clip)
		if anim == null or anim.get_track_count() == 0:
			push_error("ANIMATION BRIDGE: clip '%s' has no animation tracks." % clip)
			return

	var err := animation_player.add_animation_library(LIBRARY_NAME, native_library)
	if err != OK:
		push_error("ANIMATION BRIDGE: AnimationLibrary attach failed (error %d)." % err)
		return

	_ready_ok = true
	print("ANIMATION BRIDGE READY | hero=", hero_root.get_path(),
		" | root_node=", animation_player.root_node,
		" | fixed clips=", CLIP_KEYS,
		" | library=", LIBRARY_PATH)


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


func _on_animation_finished(animation_name: StringName) -> void:
	# Keep walking intent across the one-shot start animation. The player
	# controller need not issue another update_movement() call on this frame.
	if String(animation_name) == LIBRARY_NAME + "/start_walk" and _walk_transition_pending and is_ready():
		if current_clip == "start_walk":
			if _play("walk", 0.16):
				animation_player.speed_scale = clampf(_walk_speed / 4.4, 0.88, 1.12)
				_walk_transition_pending = false


func update_movement(speed: float, sprinting: bool, jumping: bool) -> bool:
	if not is_ready():
		return false

	if jumping:
		_walk_transition_pending = false
		if current_clip != "jump":
			return _play("jump", 0.06)
		# Hold landing pose once jump clip completes until grounded.
		return true

	if current_clip == "jump":
		current_clip = ""

	if speed <= 0.28:
		_walk_transition_pending = false
		return _play("idle", 0.20)

	if sprinting:
		_walk_transition_pending = false
		if _play("run", 0.14):
			animation_player.speed_scale = clampf(speed / 7.2, 0.90, 1.12)
			return true
		return false

	if current_clip == "idle" and _play("start_walk", 0.16):
		_walk_speed = speed
		_walk_transition_pending = true
		return true
	if current_clip == "start_walk" and animation_player.is_playing():
		_walk_speed = speed
		_walk_transition_pending = true
		return true

	_walk_transition_pending = false
	if _play("walk", 0.16):
		animation_player.speed_scale = clampf(speed / 4.4, 0.88, 1.12)
		return true
	return false
