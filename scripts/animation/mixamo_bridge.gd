extends Node
class_name MixamoBridge
## Playback-only bridge for Godot's native humanoid retarget importer.
## Never copies raw Mixamo rotations onto the hero rig at runtime.

const LIBRARY_PATH := "res://animations/player_humanoid.tres"
const CLIP_KEYS := ["idle", "start_walk", "walk", "run", "jump"]

var animation_player: AnimationPlayer
var native_library: AnimationLibrary
var current_clip := ""
var _jump_finished := false

func _ready() -> void:
	animation_player = AnimationPlayer.new()
	animation_player.name = "RetargetedHumanoidPlayer"
	# The baked library's paths are relative to the imported hero scene root.
	animation_player.root_node = NodePath("../../HeroModel")
	add_child(animation_player)

	native_library = load(LIBRARY_PATH) as AnimationLibrary
	if native_library == null or native_library.get_animation_list().size() < 5:
		push_warning("MixamoBridge: native retarget library is not generated yet. Raw Mixamo transfer is deliberately disabled.")
		return
	var err := animation_player.add_animation_library("humanoid", native_library)
	if err != OK:
		push_error("MixamoBridge: could not attach baked humanoid AnimationLibrary (error %d)." % err)
		return
	for clip in CLIP_KEYS:
		if not native_library.has_animation(clip):
			push_error("MixamoBridge: native library missing clip '%s'." % clip)
			return
	print("MixamoBridge: native Godot humanoid library ready; clips=", native_library.get_animation_list())


func is_ready() -> bool:
	return animation_player != null and native_library != null and animation_player.has_animation_library("humanoid")


func _play(clip: String, blend: float = 0.18) -> bool:
	if not is_ready() or not native_library.has_animation(clip):
		return false
	var full_name := "humanoid/" + clip
	if current_clip != clip or (not animation_player.is_playing() and clip != "jump"):
		animation_player.play(full_name, blend)
		current_clip = clip
	return true


func update_movement(speed: float, sprinting: bool, jumping: bool) -> bool:
	if not is_ready():
		return false

	if jumping:
		if current_clip != "jump":
			_jump_finished = false
			if not _play("jump", 0.06):
				return false
		elif not animation_player.is_playing():
			# Keep the jump's landing pose until physics says grounded; do not restart it midair.
			_jump_finished = true
		return true

	if current_clip == "jump":
		current_clip = ""
		_jump_finished = false

	if speed <= 0.28:
		return _play("idle", 0.20)

	if sprinting:
		if _play("run", 0.14):
			animation_player.speed_scale = clampf(speed / 7.2, 0.90, 1.12)
			return true
		return _play("walk", 0.14)

	if current_clip == "idle" and native_library.has_animation("start_walk"):
		if _play("start_walk", 0.16):
			return true
	if current_clip == "start_walk" and animation_player.is_playing():
		return true

	if _play("walk", 0.16):
		animation_player.speed_scale = clampf(speed / 4.4, 0.88, 1.12)
		return true
	return _play("idle", 0.18)
