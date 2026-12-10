extends Node
class_name MixamoBridge
## Runtime Mixamo FBX retargeter. Matches source bone names to the active hero skeleton
## and fails safely to the player's procedural animation when a clip cannot be mapped.

@export var hero_path: NodePath = NodePath("../HeroModel")

const CLIPS := {
	"idle": "res://assets/animations/mixamo/Idle.fbx",
	"start_walk": "res://assets/animations/mixamo/Start Walking.fbx",
	"walk": "res://assets/animations/mixamo/Walking.fbx",
	"run": "res://assets/animations/mixamo/Running.fbx",
	"jump": "res://assets/animations/mixamo/Jumping.fbx"
}

const BONE_ALIASES := {
	"Hips": ["hips", "hip", "pelvis", "root"],
	"Spine": ["spine", "spine1", "spine01"],
	"Spine1": ["spine1", "spine2", "spine02"],
	"Spine2": ["spine2", "spine3", "spine03", "chest"],
	"Neck": ["neck"],
	"Head": ["head"],
	"LeftShoulder": ["leftshoulder", "shoulderl"],
	"LeftArm": ["leftarm", "leftupperarm", "upperarml"],
	"LeftForeArm": ["leftforearm", "leftlowerarm", "forearml"],
	"LeftHand": ["lefthand", "handl"],
	"RightShoulder": ["rightshoulder", "shoulderr"],
	"RightArm": ["rightarm", "rightupperarm", "upperarmr"],
	"RightForeArm": ["rightforearm", "rightlowerarm", "forearmr"],
	"RightHand": ["righthand", "handr"],
	"LeftUpLeg": ["leftupleg", "leftthigh", "thighl"],
	"LeftLeg": ["leftleg", "leftcalf", "leftlowerleg", "legl"],
	"LeftFoot": ["leftfoot", "footl"],
	"LeftToeBase": ["lefttoebase", "lefttoes", "toesl"],
	"RightUpLeg": ["rightupleg", "rightthigh", "thighr"],
	"RightLeg": ["rightleg", "rightcalf", "rightlowerleg", "legr"],
	"RightFoot": ["rightfoot", "footr"],
	"RightToeBase": ["righttoebase", "righttoes", "toesr"]
}

var target_skeleton: Skeleton3D
var animation_player: AnimationPlayer
var loaded_clips: Dictionary = {}
var current_clip := ""
var _target_library: AnimationLibrary
var _target_bones: Dictionary = {}


func _ready() -> void:
	var hero := get_node_or_null(hero_path)
	if hero == null:
		push_warning("MixamoBridge: HeroModel missing; procedural animation will be used.")
		return
	target_skeleton = _find_skeleton(hero)
	if target_skeleton == null:
		push_warning("MixamoBridge: no Skeleton3D under HeroModel; procedural animation will be used.")
		return

	for i in range(target_skeleton.get_bone_count()):
		var bone_name := String(target_skeleton.get_bone_name(i))
		_target_bones[_normalize_bone(bone_name)] = bone_name

	animation_player = AnimationPlayer.new()
	animation_player.name = "RetargetedMixamoPlayer"
	animation_player.root_node = NodePath("..")
	add_child(animation_player)
	_target_library = AnimationLibrary.new()
	animation_player.add_animation_library("", _target_library)
	_load_clips()
	print("MixamoBridge summary: ", loaded_clips.keys(), " / ", CLIPS.keys().size(), " clips")


func _normalize_bone(value: String) -> String:
	var result := value.to_lower()
	result = result.replace("mixamorig:", "").replace("mixamorig_", "")
	result = result.replace("mixamorig", "")
	for token in ["_", "-", ".", " ", ":", "|"]:
		result = result.replace(token, "")
	return result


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


func _find_target_bone(source_bone: String) -> String:
	var normalized := _normalize_bone(source_bone)
	if _target_bones.has(normalized):
		return String(_target_bones[normalized])
	var aliases: Array = BONE_ALIASES.get(source_bone, [])
	for alias in aliases:
		var key := _normalize_bone(String(alias))
		if _target_bones.has(key):
			return String(_target_bones[key])
	return ""


func _load_clips() -> void:
	for clip_key in CLIPS:
		var clip_path := String(CLIPS[clip_key])
		if not ResourceLoader.exists(clip_path):
			push_warning("MixamoBridge: missing animation file: " + clip_path)
			continue
		var packed := load(clip_path) as PackedScene
		if packed == null:
			push_warning("MixamoBridge: FBX import is not a PackedScene: " + clip_path)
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
					if source_animation == null:
						continue
					var converted := _retarget_animation(source_animation)
					if converted == null:
						continue
					var final_name := String(clip_key)
					if _target_library.has_animation(final_name):
						final_name += "_" + String(animation_name)
					var add_error := _target_library.add_animation(final_name, converted)
					if add_error != OK:
						push_warning("MixamoBridge: could not add clip " + final_name)
						continue
					loaded_clips[String(clip_key)] = final_name
					added_for_clip = true
					break
				if added_for_clip:
					break
			if added_for_clip:
				break

		source_root.queue_free()
		if not added_for_clip:
			push_warning("MixamoBridge: no matching skeleton tracks in " + String(clip_key))


func _normalize_bone_name(value: String) -> String:
	var result := value.to_lower().replace("mixamorig:", "").replace("mixamorig_", "")
	for character in ["_", ".", ":", " ", "-", "/"]:
		result = result.replace(character, "")
	return result


func _resolve_target_bone(source_bone: String) -> String:
	var preferred := String(BONE_MAP[source_bone])
	if target_skeleton.find_bone(preferred) >= 0:
		return preferred
	var aliases := {
		"Hips": ["hips", "pelvis", "root"],
		"Spine": ["spine", "spine1", "spine01"],
		"Spine1": ["spine1", "spine2", "chest", "spine02"],
		"Spine2": ["spine2", "spine3", "upperchest", "spine03"],
		"Neck": ["neck"], "Head": ["head"],
		"LeftShoulder": ["leftshoulder", "shoulderl"],
		"LeftArm": ["leftarm", "leftupperarm", "armstretchl"],
		"LeftForeArm": ["leftforearm", "leftlowerarm", "forearmstretchl"],
		"LeftHand": ["lefthand", "handl"],
		"RightShoulder": ["rightshoulder", "shoulderr"],
		"RightArm": ["rightarm", "rightupperarm", "armstretchr"],
		"RightForeArm": ["rightforearm", "rightlowerarm", "forearmstretchr"],
		"RightHand": ["righthand", "handr"],
		"LeftUpLeg": ["leftupleg", "leftthigh", "thighstretchl"],
		"LeftLeg": ["leftleg", "leftcalf", "leftlowerleg", "legstretchl"],
		"LeftFoot": ["leftfoot", "footl"], "LeftToeBase": ["lefttoebase", "lefttoes", "toes01l"],
		"RightUpLeg": ["rightupleg", "rightthigh", "thighstretchr"],
		"RightLeg": ["rightleg", "rightcalf", "rightlowerleg", "legstretchr"],
		"RightFoot": ["rightfoot", "footr"], "RightToeBase": ["righttoebase", "righttoes", "toes01r"]
	}
	var normalized_names: Dictionary = {}
	for i in range(target_skeleton.get_bone_count()):
		var actual := String(target_skeleton.get_bone_name(i))
		normalized_names[_normalize_bone_name(actual)] = actual
	for alias in aliases.get(source_bone, []):
		var key := _normalize_bone_name(String(alias))
		if normalized_names.has(key):
			return String(normalized_names[key])
	return ""


func _retarget_animation(source: Animation) -> Animation:
	var converted := source.duplicate(true) as Animation
	var target_path := get_path_to(target_skeleton)
	var converted_tracks := 0
	var skipped_bones: Array[String] = []

	for track_index in range(converted.get_track_count()):
		var original_path: NodePath = converted.track_get_path(track_index)
		var normalized_path := _normalize_bone_name(String(original_path))
		var final_subname := ""
		if original_path.get_subname_count() > 0:
			final_subname = _normalize_bone_name(String(original_path.get_subname(original_path.get_subname_count() - 1)))
		var matched_source := ""
		for source_bone in BONE_MAP:
			var token := _normalize_bone_name(String(source_bone))
			if normalized_path.ends_with("mixamorig" + token) or normalized_path.ends_with(token) or final_subname.ends_with(token):
				matched_source = String(source_bone)
				break
		if matched_source.is_empty():
			continue
		var target_bone := _resolve_target_bone(matched_source)
		if target_bone.is_empty():
			if not skipped_bones.has(matched_source):
				skipped_bones.append(matched_source)
			continue
		converted.track_set_path(track_index, NodePath(String(target_path) + ":" + target_bone))
		converted_tracks += 1

	if converted_tracks == 0:
		return null
	if converted_tracks < 12:
		push_warning("MixamoBridge: only %d tracks mapped; missing target roles: %s" % [converted_tracks, ", ".join(skipped_bones)])
	else:
		print("MixamoBridge: retargeted ", converted_tracks, " tracks.")
	return converted

func play_clip(clip_key: String) -> bool:
	if animation_player == null or not loaded_clips.has(clip_key):
		return false
	var animation_name := String(loaded_clips[clip_key])
	if current_clip != clip_key or not animation_player.is_playing():
		animation_player.play(animation_name, 0.16)
		current_clip = clip_key
	return true


func update_movement(speed: float, sprinting: bool, jumping: bool) -> bool:
	var desired := "idle"
	if jumping and loaded_clips.has("jump"):
		desired = "jump"
	elif speed > 0.35:
		desired = "run" if sprinting and loaded_clips.has("run") else "walk"
	if not loaded_clips.has(desired) or not play_clip(desired):
		return false
	if desired == "walk":
		animation_player.speed_scale = clampf(speed / 4.8, 0.75, 1.4)
	elif desired == "run":
		animation_player.speed_scale = clampf(speed / 8.6, 0.85, 1.3)
	else:
		animation_player.speed_scale = 1.0
	return true
