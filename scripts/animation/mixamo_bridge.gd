extends Node
class_name MixamoBridge
## Loads the downloaded Mixamo FBX clips and redirects their humanoid bone tracks
## onto the existing hero Skeleton3D. The player's procedural animation remains fallback.

@export var hero_path: NodePath = NodePath("../HeroModel")

const CLIPS := {
	"idle": "res://assets/animations/mixamo/Idle.fbx",
	"start_walk": "res://assets/animations/mixamo/Start Walking.fbx",
	"walk": "res://assets/animations/mixamo/Walking.fbx",
	"run": "res://assets/animations/mixamo/Running.fbx",
	"jump": "res://assets/animations/mixamo/Jumping.fbx"
}

const BONE_MAP := {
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
var _target_library: AnimationLibrary
var _target_bone_names: Dictionary = {}

const TARGET_BONE_ALIASES := {
	"Hips": ["root.x", "hips", "pelvis"],
	"Spine": ["spine_01.x", "spine"],
	"Spine1": ["spine_02.x", "spine1", "chest"],
	"Spine2": ["spine_03.x", "spine2", "upperchest"],
	"Neck": ["neck.x", "neck"],
	"Head": ["head.x", "head"],
	"LeftShoulder": ["shoulder.l", "leftshoulder"],
	"LeftArm": ["arm_stretch.l", "leftupperarm", "leftarm"],
	"LeftForeArm": ["forearm_stretch.l", "leftlowerarm", "leftforearm"],
	"LeftHand": ["hand.l", "lefthand"],
	"RightShoulder": ["shoulder.r", "rightshoulder"],
	"RightArm": ["arm_stretch.r", "rightupperarm", "rightarm"],
	"RightForeArm": ["forearm_stretch.r", "rightlowerarm", "rightforearm"],
	"RightHand": ["hand.r", "righthand"],
	"LeftUpLeg": ["thigh_stretch.l", "leftupperleg", "leftthigh"],
	"LeftLeg": ["leg_stretch.l", "leftlowerleg", "leftcalf"],
	"LeftFoot": ["foot.l", "leftfoot"],
	"LeftToeBase": ["toes_01.l", "lefttoes", "lefttoebase"],
	"RightUpLeg": ["thigh_stretch.r", "rightupperleg", "rightthigh"],
	"RightLeg": ["leg_stretch.r", "rightlowerleg", "rightcalf"],
	"RightFoot": ["foot.r", "rightfoot"],
	"RightToeBase": ["toes_01.r", "righttoes", "righttoebase"]
}


func _ready() -> void:
	var hero := get_node_or_null(hero_path)
	if hero == null:
		push_error("MixamoBridge: HeroModel not found at " + str(hero_path))
		return
	target_skeleton = _find_skeleton(hero)
	if target_skeleton == null:
		push_error("MixamoBridge: no Skeleton3D found under HeroModel")
		return
	_target_bone_names.clear()
	for bone_index in range(target_skeleton.get_bone_count()):
		var actual_name := String(target_skeleton.get_bone_name(bone_index))
		_target_bone_names[actual_name.to_lower()] = actual_name
	print("MixamoBridge: active hero skeleton has ", target_skeleton.get_bone_count(), " bones.")
	print("MixamoBridge: resolved humanoid targets: ", _resolved_target_count(), "/22")

	animation_player = AnimationPlayer.new()
	animation_player.name = "RetargetedMixamoPlayer"
	animation_player.root_node = NodePath("..")
	add_child(animation_player)
	_target_library = AnimationLibrary.new()
	animation_player.add_animation_library("", _target_library)
	_load_clips()


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _find_animation_players(node: Node, output: Array[AnimationPlayer]) -> void:
	if node is AnimationPlayer:
		output.append(node as AnimationPlayer)
	for child in node.get_children():
		_find_animation_players(child, output)


func _load_clips() -> void:
	for clip_key in CLIPS:
		var packed := load(CLIPS[clip_key]) as PackedScene
		if packed == null:
			push_warning("MixamoBridge: FBX did not import as a PackedScene: " + CLIPS[clip_key])
			continue

		var source_root := packed.instantiate()
		add_child(source_root)
		var players: Array[AnimationPlayer] = []
		_find_animation_players(source_root, players)
		var added_for_clip := false

		for source_player in players:
			for library_name in source_player.get_animation_library_list():
				var source_library := source_player.get_animation_library(library_name)
				if source_library == null:
					continue
				for animation_name in source_library.get_animation_list():
					var source_animation := source_library.get_animation(animation_name)
					var source_skeleton := _find_skeleton(source_root)
					var converted := _retarget_animation(source_animation, source_skeleton)
					if converted == null:
						continue
					if String(clip_key) in ["idle", "walk", "run"]:
						converted.loop_mode = Animation.LOOP_LINEAR
					else:
						converted.loop_mode = Animation.LOOP_NONE
					var final_name := String(clip_key)
					if _target_library.has_animation(final_name):
						final_name += "_" + String(animation_name)
					_target_library.add_animation(final_name, converted)
					loaded_clips[String(clip_key)] = final_name
					added_for_clip = true
					break
				if added_for_clip:
					break
			if added_for_clip:
				break

		source_root.queue_free()
		if not added_for_clip:
			push_warning("MixamoBridge: no usable bone animation found in " + String(clip_key))

	print("MixamoBridge loaded clips: ", loaded_clips.keys())


func _retarget_animation(source: Animation, source_skeleton: Skeleton3D) -> Animation:
	if source_skeleton == null:
		push_warning("MixamoBridge: source FBX has no skeleton; clip rejected.")
		return null

	var converted := source.duplicate(true) as Animation
	var target_path := get_path_to(target_skeleton)
	var converted_tracks := 0

	for track_index in range(converted.get_track_count()):
		var original_path: NodePath = converted.track_get_path(track_index)
		var original_text := String(original_path).to_lower()
		var matched_source := ""
		for source_bone in BONE_MAP:
			var lower_bone := String(source_bone).to_lower()
			if original_text.ends_with(":mixamorig_" + lower_bone) or original_text.ends_with(":mixamorig:" + lower_bone) or original_text.ends_with(":" + lower_bone):
				matched_source = String(source_bone)
				break
		if matched_source.is_empty() or converted.track_get_type(track_index) != Animation.TYPE_ROTATION_3D:
			continue

		var source_index := _find_named_bone(source_skeleton, matched_source)
		var target_name := _resolve_target_bone(matched_source)
		var target_index := target_skeleton.find_bone(target_name)
		if source_index < 0 or target_index < 0:
			continue

		# Crucial: do not copy Mixamo local rotations straight onto a different rig.
		# Transfer the animated delta from the source rest pose into the target rest pose.
		var source_rest := source_skeleton.get_bone_rest(source_index).basis.get_rotation_quaternion().normalized()
		var target_rest := target_skeleton.get_bone_rest(target_index).basis.get_rotation_quaternion().normalized()
		var source_rest_inverse := source_rest.inverse()
		for key_index in range(converted.track_get_key_count(track_index)):
			var source_value = converted.track_get_key_value(track_index, key_index)
			if source_value is Quaternion:
				var source_pose: Quaternion = source_value
				var delta := source_rest_inverse * source_pose
				var corrected_pose := (target_rest * delta).normalized()
				converted.track_set_key_value(track_index, key_index, corrected_pose)

		converted.track_set_path(track_index, NodePath(String(target_path) + ":" + target_name))
		converted_tracks += 1

	if converted_tracks < 12:
		push_warning("MixamoBridge: rejected clip with only %d rest-corrected rotation tracks." % converted_tracks)
		return null
	print("MixamoBridge: rest-pose corrected ", converted_tracks, " rotation tracks")
	return converted


func _find_named_bone(skeleton: Skeleton3D, requested: String) -> int:
	var wanted := _normalize_bone_name(requested)
	for index in range(skeleton.get_bone_count()):
		if _normalize_bone_name(String(skeleton.get_bone_name(index))) == wanted:
			return index
	return -1


func _normalize_bone_name(value: String) -> String:
	return value.to_lower().replace("mixamorig", "").replace("_", "").replace(":", "").replace(".", "").replace(" ", "")


func _resolve_target_bone(source_bone: String) -> String:
	var aliases: Array = TARGET_BONE_ALIASES.get(source_bone, [])
	for alias in aliases:
		var key := String(alias).to_lower()
		if _target_bone_names.has(key):
			return String(_target_bone_names[key])
	return ""

func _resolved_target_count() -> int:
	var count := 0
	for source_bone in TARGET_BONE_ALIASES:
		if not _resolve_target_bone(String(source_bone)).is_empty():
			count += 1
	return count


func play_clip(clip_key: String) -> bool:
	if animation_player == null or not loaded_clips.has(clip_key):
		return false
	var animation_name := String(loaded_clips[clip_key])
	if current_clip != clip_key or not animation_player.is_playing():
		animation_player.play(animation_name, 0.28)
		current_clip = clip_key
	return true


func update_movement(speed: float, sprinting: bool, jumping: bool) -> bool:
	var desired := "idle"
	if jumping and loaded_clips.has("jump"):
		desired = "jump"
	elif speed > 0.35:
		# Finish the one-shot start-walk transition before entering steady gait.
		if current_clip == "start_walk" and animation_player.is_playing():
			return true
		if current_clip == "idle" and loaded_clips.has("start_walk"):
			desired = "start_walk"
		else:
			desired = "run" if sprinting and loaded_clips.has("run") else "walk"
	if not loaded_clips.has(desired):
		return false
	if not play_clip(desired):
		return false
	if desired == "walk":
		animation_player.speed_scale = clampf(speed / 4.8, 0.75, 1.4)
	elif desired == "run":
		animation_player.speed_scale = clampf(speed / 8.6, 0.85, 1.3)
	else:
		animation_player.speed_scale = 1.0
	return true
