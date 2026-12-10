extends Node
class_name MixamoBridge
## Runtime Mixamo FBX retargeter. Maps imported Mixamo tracks onto the active HeroModel skeleton.
## Missing clips or unmatched rigs are reported and leave the player's procedural fallback available.

@export var hero_path: NodePath = NodePath("../HeroModel")

const CLIPS := {
	"idle": "res://assets/animations/mixamo/Idle.fbx",
	"start_walk": "res://assets/animations/mixamo/Start Walking.fbx",
	"walk": "res://assets/animations/mixamo/Walking.fbx",
	"run": "res://assets/animations/mixamo/Running.fbx",
	"jump": "res://assets/animations/mixamo/Jumping.fbx"
}

const SOURCE_BONES := [
	"Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
	"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
	"RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"
]

const BONE_ALIASES := {
	"Hips": ["hips", "hip", "pelvis", "root", "root.x"],
	"Spine": ["spine", "spine01", "spine_01.x"],
	"Spine1": ["spine1", "spine02", "spine_02.x"],
	"Spine2": ["spine2", "spine03", "chest", "upperchest", "spine_03.x"],
	"Neck": ["neck"],
	"Head": ["head"],
	"LeftShoulder": ["leftshoulder", "shoulderl", "shoulder.l"],
	"LeftArm": ["leftarm", "leftupperarm", "upperarml", "arm_stretch.l"],
	"LeftForeArm": ["leftforearm", "leftlowerarm", "forearml", "forearm_stretch.l"],
	"LeftHand": ["lefthand", "handl", "hand.l"],
	"RightShoulder": ["rightshoulder", "shoulderr", "shoulder.r"],
	"RightArm": ["rightarm", "rightupperarm", "upperarmr", "arm_stretch.r"],
	"RightForeArm": ["rightforearm", "rightlowerarm", "forearmr", "forearm_stretch.r"],
	"RightHand": ["righthand", "handr", "hand.r"],
	"LeftUpLeg": ["leftupleg", "leftthigh", "thighl", "thigh_stretch.l"],
	"LeftLeg": ["leftleg", "leftcalf", "leftlowerleg", "legl", "leg_stretch.l"],
	"LeftFoot": ["leftfoot", "footl", "foot.l"],
	"LeftToeBase": ["lefttoebase", "lefttoes", "toesl", "toes_01.l"],
	"RightUpLeg": ["rightupleg", "rightthigh", "thighr", "thigh_stretch.r"],
	"RightLeg": ["rightleg", "rightcalf", "rightlowerleg", "legr", "leg_stretch.r"],
	"RightFoot": ["rightfoot", "footr", "foot.r"],
	"RightToeBase": ["righttoebase", "righttoes", "toesr", "toes_01.r"]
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
		push_warning("MixamoBridge: HeroModel not found at " + str(hero_path) + "; using procedural fallback.")
		return
	target_skeleton = _find_skeleton(hero)
	if target_skeleton == null:
		push_warning("MixamoBridge: no Skeleton3D found; using procedural fallback.")
		return

	for index in range(target_skeleton.get_bone_count()):
		var actual_name := String(target_skeleton.get_bone_name(index))
		_target_bones[_normalize_bone(actual_name)] = actual_name

	animation_player = AnimationPlayer.new()
	animation_player.name = "RetargetedMixamoPlayer"
	animation_player.root_node = NodePath("..")
	add_child(animation_player)
	_target_library = AnimationLibrary.new()
	var library_error := animation_player.add_animation_library("", _target_library)
	if library_error != OK:
		push_error("MixamoBridge: could not create runtime animation library.")
		animation_player.queue_free()
		animation_player = null
		return

	_load_clips()
	print("MixamoBridge result: ", loaded_clips.size(), "/", CLIPS.size(), " animations loaded: ", loaded_clips.keys())


func _normalize_bone(value: String) -> String:
	var result := value.to_lower()
	for token in ["mixamorig:", "mixamorig_", "mixamorig", "armature|", "armature:", "_", "-", ".", " ", ":", "|", "/"]:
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


func _resolve_target_bone(source_bone: String) -> String:
	var aliases: Array = BONE_ALIASES.get(source_bone, [])
	for candidate in [source_bone] + aliases:
		var key := _normalize_bone(String(candidate))
		if _target_bones.has(key):
			return String(_target_bones[key])
	return ""


func _source_bone_from_track(track_path: NodePath) -> String:
	var candidates: Array[String] = []
	for index in range(track_path.get_subname_count()):
		candidates.append(String(track_path.get_subname(index)))
	candidates.append(String(track_path))
	for candidate in candidates:
		var key := _normalize_bone(candidate)
		for source_bone in SOURCE_BONES:
			var source_key := _normalize_bone(String(source_bone))
			if key == source_key or key.ends_with(source_key):
				return String(source_bone)
	return ""


func _load_clips() -> void:
	for clip_key in CLIPS:
		var clip_path := String(CLIPS[clip_key])
		if not ResourceLoader.exists(clip_path):
			push_warning("MixamoBridge: missing FBX: " + clip_path)
			continue
		var packed := load(clip_path) as PackedScene
		if packed == null:
			push_warning("MixamoBridge: FBX did not import as PackedScene: " + clip_path)
			continue

		var source_root := packed.instantiate()
		add_child(source_root)
		var players: Array[AnimationPlayer] = []
		_find_animation_players(source_root, players)
		var added := false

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
						final_name += "_" + String(animation_name).replace("/", "_")
					if _target_library.add_animation(final_name, converted) != OK:
						push_warning("MixamoBridge: failed to register " + final_name)
						continue
					loaded_clips[String(clip_key)] = final_name
					added = true
					break
				if added:
					break
			if added:
				break

		source_root.queue_free()
		if not added:
			push_warning("MixamoBridge: no compatible humanoid tracks found in " + clip_path)


func _retarget_animation(source: Animation) -> Animation:
	var converted := source.duplicate(true) as Animation
	var target_path := get_path_to(target_skeleton)
	var mapped_tracks := 0
	var missing_targets: Array[String] = []

	for track_index in range(converted.get_track_count()):
		var original_path: NodePath = converted.track_get_path(track_index)
		var source_bone := _source_bone_from_track(original_path)
		if source_bone.is_empty():
			continue
		var target_bone := _resolve_target_bone(source_bone)
		if target_bone.is_empty():
			if not missing_targets.has(source_bone):
				missing_targets.append(source_bone)
			continue
		converted.track_set_path(track_index, NodePath(String(target_path) + ":" + target_bone))
		mapped_tracks += 1

	if mapped_tracks == 0:
		return null
	if mapped_tracks < 10:
		push_warning("MixamoBridge: only %d bone tracks mapped; unmatched roles: %s" % [mapped_tracks, ", ".join(missing_targets)])
	else:
		print("MixamoBridge: mapped ", mapped_tracks, " bone tracks.")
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
	if not play_clip(desired):
		return false
	if desired == "walk":
		animation_player.speed_scale = clampf(speed / 4.8, 0.75, 1.4)
	elif desired == "run":
		animation_player.speed_scale = clampf(speed / 8.6, 0.85, 1.3)
	else:
		animation_player.speed_scale = 1.0
	return true
