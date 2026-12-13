@tool
extends EditorScript
## One-time editor setup for Godot's native humanoid retarget importer.
## Uses separate BoneMaps for the existing custom hero rig and Mixamo FBX source rigs.
## Run from the Script editor: File > Run.

const HERO_SOURCE := "res://assets/models/candidates/male-adult-04-godot.glb"
const CLIPS := {
	"idle": "res://assets/animations/mixamo/Idle.fbx",
	"start_walk": "res://assets/animations/mixamo/Start Walking.fbx",
	"walk": "res://assets/animations/mixamo/Walking.fbx",
	"run": "res://assets/animations/mixamo/Running.fbx",
	"jump": "res://assets/animations/mixamo/Jumping.fbx"
}
const MAP_DIR := "res://assets/retarget/bonemaps/"
const LIBRARY_PATH := "res://animations/player_humanoid.tres"
const UNIQUE_SKELETON_NAME := "GeneralSkeleton"

# Captured from the actual hero Skeleton3D during setup; never assume alias[0]
# is the imported bone name (some compatible rigs use alternate labels).
var _hero_actual_bones: Dictionary = {}

# Existing hero rig names from the project's previous bridge, matched case-insensitively.
const HERO_BONE_ALIASES := {
	"Hips": ["bip01 pelvis", "bip01 hips", "pelvis", "hips"],
	"Spine": ["bip01 spine", "spine"],
	"Chest": ["bip01 spine1", "spine1", "chest"],
	"UpperChest": ["bip01 spine2", "spine2", "upperchest"],
	"Neck": ["bip01 neck", "neck"],
	"Head": ["bip01 head", "head"],
	"LeftShoulder": ["bip01 l clavicle", "bip01 l shoulder", "leftshoulder"],
	"LeftUpperArm": ["bip01 l upperarm", "bip01 l arm", "leftupperarm", "leftarm"],
	"LeftLowerArm": ["bip01 l forearm", "bip01 l lowerarm", "leftforearm", "leftlowerarm"],
	"LeftHand": ["bip01 l hand", "lefthand"],
	"RightShoulder": ["bip01 r clavicle", "bip01 r shoulder", "rightshoulder"],
	"RightUpperArm": ["bip01 r upperarm", "bip01 r arm", "rightupperarm", "rightarm"],
	"RightLowerArm": ["bip01 r forearm", "bip01 r lowerarm", "rightforearm", "rightlowerarm"],
	"RightHand": ["bip01 r hand", "righthand"],
	"LeftUpperLeg": ["bip01 l thigh", "leftupperleg", "leftthigh"],
	"LeftLowerLeg": ["bip01 l calf", "bip01 l shin", "leftlowerleg", "leftcalf"],
	"LeftFoot": ["bip01 l foot", "leftfoot"],
	"LeftToes": ["bip01 l toe0", "bip01 l toe", "lefttoes", "lefttoebase"],
	"RightUpperLeg": ["bip01 r thigh", "rightupperleg", "rightthigh"],
	"RightLowerLeg": ["bip01 r calf", "bip01 r shin", "rightlowerleg", "rightcalf"],
	"RightFoot": ["bip01 r foot", "rightfoot"],
	"RightToes": ["bip01 r toe0", "bip01 r toe", "righttoes", "righttoebase"]
}
const MIXAMO_TO_PROFILE := {
	"Hips": "Hips", "Spine": "Spine", "Spine1": "Chest", "Spine2": "UpperChest",
	"Neck": "Neck", "Head": "Head",
	"LeftShoulder": "LeftShoulder", "LeftArm": "LeftUpperArm",
	"LeftForeArm": "LeftLowerArm", "LeftHand": "LeftHand",
	"RightShoulder": "RightShoulder", "RightArm": "RightUpperArm",
	"RightForeArm": "RightLowerArm", "RightHand": "RightHand",
	"LeftUpLeg": "LeftUpperLeg", "LeftLeg": "LeftLowerLeg",
	"LeftFoot": "LeftFoot", "LeftToeBase": "LeftToes",
	"RightUpLeg": "RightUpperLeg", "RightLeg": "RightLowerLeg",
	"RightFoot": "RightFoot", "RightToeBase": "RightToes"
}
const REQUIRED_PROFILE_BONES := [
	"Hips", "Spine", "Chest", "Neck", "Head",
	"LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm",
	"LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg"
]
const IMPORT_OPTIONS := {
	"retarget/bone_renamer/rename_bones": true,
	"retarget/bone_renamer/unique_node/make_unique": true,
	"retarget/bone_renamer/unique_node/skeleton_name": UNIQUE_SKELETON_NAME,
	"retarget/rest_fixer/apply_node_transforms": true,
	"retarget/rest_fixer/normalize_position_tracks": true,
	"retarget/rest_fixer/reset_all_bone_poses_after_import": true,
	"retarget/rest_fixer/retarget_method": 1,
	"retarget/remove_tracks/except_bone_transform": true,
	"retarget/remove_tracks/unimportant_positions": true,
	"retarget/remove_tracks/unmapped_bones": true
}

func _run() -> void:
	# Always rebuild: clip count alone cannot prove tracks target the hero rig.
	print("\n=== NALLUR SYNDICATE HUMANOID RETARGET SETUP ===")
	var hero_file := FileAccess.open(HERO_SOURCE, FileAccess.READ)
	if hero_file == null or hero_file.get_length() < 1000000:
		push_error("Retarget setup stopped: HERO_SOURCE is missing or is not the real full-size hero GLB: " + HERO_SOURCE)
		return
	var hero := _instantiate_scene(HERO_SOURCE)
	if hero == null:
		push_error("Retarget setup stopped: hero GLB could not be loaded.")
		return
	var hero_skeleton := _find_skeleton(hero)
	if hero_skeleton == null:
		hero.free()
		push_error("Retarget setup stopped: no Skeleton3D found in hero GLB.")
		return

	var hero_skeleton_path := _relative_node_path(hero, hero_skeleton)
	var target_skeleton_track_path := ""
	# The imported hero scene may retain its original Skeleton3D node name even
	# when FBX source skeletons are renamed by the retarget importer. Resolve the
	# target path again from the freshly reimported hero instead of guessing it.
	if hero_skeleton.get_bone_count() < 60:
		hero.free()
		push_error("Retarget setup stopped: expected the full hero skeleton, found only %d bones." % hero_skeleton.get_bone_count())
		return
	print("Retarget target verified: %d bones in %s" % [hero_skeleton.get_bone_count(), HERO_SOURCE])
	var hero_map := _build_hero_bone_map(hero_skeleton)
	if hero_map == null:
		hero.free()
		return
	var hero_map_path := MAP_DIR + "hero_humanoid_bonemap.tres"
	if _save_resource(hero_map, hero_map_path) != OK:
		hero.free()
		push_error("Could not save hero BoneMap.")
		return
	hero.free()

	var reimport_paths := PackedStringArray()
	if _configure_import(HERO_SOURCE, hero_map_path, hero_skeleton_path) != OK:
		return
	reimport_paths.append(HERO_SOURCE)

	for clip_key in CLIPS:
		var clip_path: String = CLIPS[clip_key]
		var source_root := _instantiate_scene(clip_path)
		if source_root == null:
			push_error("Could not load Mixamo source: " + clip_path)
			return
		var source_skeleton := _find_skeleton(source_root)
		if source_skeleton == null:
			source_root.free()
			push_error("No Skeleton3D found in animation source: " + clip_path)
			return
		var source_skeleton_path := _relative_node_path(source_root, source_skeleton)
		var source_map := _build_mixamo_bone_map(source_skeleton)
		source_root.free()
		if source_map == null:
			push_error("Mixamo skeleton did not map enough humanoid bones: " + clip_path)
			return
		var safe_key := String(clip_key)
		var map_path := MAP_DIR + "mixamo_" + safe_key + "_bonemap.tres"
		if _save_resource(source_map, map_path) != OK:
			push_error("Could not save source BoneMap: " + map_path)
			return
		if _configure_import(clip_path, map_path, source_skeleton_path) != OK:
			return
		reimport_paths.append(clip_path)

	print("Reimporting hero and five Mixamo clips with Godot's native Rest Fixer...")
	var editor_fs := EditorInterface.get_resource_filesystem()
	var main_loop := Engine.get_main_loop() as SceneTree
	if main_loop == null:
		push_error("Retarget setup stopped: editor SceneTree is unavailable.")
		return

	# Connect BEFORE starting each asynchronous filesystem operation. Waiting
	# after scan()/reimport_files() can miss a fast signal and leave the setup
	# script suspended until CI's global quit-after timeout.
	# Dictionaries are reference types in GDScript, so the signal callbacks can
	# safely update these flags from their captured lambda scope.
	var scan_state := {"finished": false}
	var scan_callback := func() -> void:
		scan_state["finished"] = true
	editor_fs.filesystem_changed.connect(scan_callback, CONNECT_ONE_SHOT)
	editor_fs.scan()
	var scan_deadline := Time.get_ticks_msec() + 120000
	while not bool(scan_state["finished"]) and Time.get_ticks_msec() < scan_deadline:
		await main_loop.process_frame
	if not bool(scan_state["finished"]):
		push_error("Retarget setup stopped: Godot filesystem scan timed out after 120 seconds.")
		return

	# Reimport explicitly after the scan so all six files use the new BoneMaps.
	# The callback is armed before reimport_files() to guarantee we observe its
	# completion signal rather than waiting forever after the importer finishes.
	var reimport_state := {"finished": false}
	var reimport_callback := func(_resources: PackedStringArray) -> void:
		reimport_state["finished"] = true
	editor_fs.resources_reimported.connect(reimport_callback, CONNECT_ONE_SHOT)
	editor_fs.reimport_files(reimport_paths)
	var reimport_deadline := Time.get_ticks_msec() + 180000
	while not bool(reimport_state["finished"]) and Time.get_ticks_msec() < reimport_deadline:
		await main_loop.process_frame
	if not bool(reimport_state["finished"]):
		push_error("Retarget setup stopped: Godot did not signal completion of the six asset reimports within 180 seconds.")
		return
	print("Godot import pipeline finished; extracting freshly imported animation scenes.")

	# Reopen the hero after import and use its real Skeleton3D path and bone names.
	# This avoids assuming the target is called GeneralSkeleton when Godot kept
	# the original root/Skeleton3D node name.
	var imported_hero := _instantiate_scene(HERO_SOURCE)
	if imported_hero == null:
		push_error("Retarget setup stopped: could not reload the freshly imported hero.")
		return
	var imported_skeleton := _find_skeleton(imported_hero)
	if imported_skeleton == null:
		imported_hero.free()
		push_error("Retarget setup stopped: freshly imported hero has no Skeleton3D.")
		return
	target_skeleton_track_path = _relative_node_path(imported_hero, imported_skeleton)
	if target_skeleton_track_path.is_empty():
		imported_hero.free()
		push_error("Retarget setup stopped: could not resolve the imported hero Skeleton3D path.")
		return
	for profile_name in _hero_actual_bones.keys():
		var actual_name := String(_hero_actual_bones[profile_name])
		if imported_skeleton.find_bone(actual_name) < 0:
			if imported_skeleton.find_bone(String(profile_name)) >= 0:
				_hero_actual_bones[profile_name] = String(profile_name)
			else:
				imported_hero.free()
				push_error("Retarget setup stopped: mapped hero bone '%s' for role '%s' is missing after import." % [actual_name, String(profile_name)])
				return
	print("Imported hero target: %s (%d bones)" % [target_skeleton_track_path, imported_skeleton.get_bone_count()])
	imported_hero.free()

	var library := _extract_library(target_skeleton_track_path)
	if library == null or library.get_animation_list().size() < 5:
		push_error("Retarget import completed, but five usable clips were not extracted. Check the Import dock errors; the existing player animation fallback remains active.")
		return
	if FileAccess.file_exists(LIBRARY_PATH):
		var dated_backup := LIBRARY_PATH + ".pre-retarget-" + Time.get_datetime_string_from_system().replace(":", "-") + ".bak"
		var copy_error: Error = DirAccess.copy_absolute(ProjectSettings.globalize_path(LIBRARY_PATH), ProjectSettings.globalize_path(dated_backup))
		if copy_error != OK:
			push_error("Could not back up existing animation library; refusing to overwrite it.")
			return
		print("Existing AnimationLibrary backed up to: ", dated_backup)
	if _save_resource(library, LIBRARY_PATH) != OK:
		push_error("Could not save retargeted AnimationLibrary.")
		return
	print("SUCCESS: saved ", LIBRARY_PATH, " with ", library.get_animation_list().size(), " clips.")
	print("The player scene is already wired to RetargetedHumanoidPlayer. Run the game and test idle, walk, run, and jump.")
	print("NOTE: This is editor-side import processing; visually test the result on the phone before treating it as approved.")

func _instantiate_scene(path: String) -> Node:
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	return packed.instantiate()

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _relative_node_path(root: Node, target: Node) -> String:
	var parts: PackedStringArray = []
	var current: Node = target
	while current != null and current != root:
		parts.insert(0, String(current.name))
		current = current.get_parent()
	if current != root:
		return ""
	return "/".join(parts)

func _build_hero_bone_map(skeleton: Skeleton3D) -> BoneMap:
	var profile := SkeletonProfileHumanoid.new()
	var bone_map := BoneMap.new()
	bone_map.set_profile(profile)
	var actual_names: Dictionary = {}
	_hero_actual_bones.clear()
	for i in range(skeleton.get_bone_count()):
		var name := String(skeleton.get_bone_name(i)).to_lower().strip_edges()
		actual_names[name] = String(skeleton.get_bone_name(i))
	var mapped := 0
	var missing: PackedStringArray = []
	for profile_name in HERO_BONE_ALIASES:
		if profile.find_bone(profile_name) < 0:
			continue
		var matched := ""
		for alias in HERO_BONE_ALIASES[profile_name]:
			if actual_names.has(alias):
				matched = String(actual_names[alias])
				break
		if not matched.is_empty():
			bone_map.set_skeleton_bone_name(profile_name, matched)
			_hero_actual_bones[String(profile_name)] = matched # Preserve the actual target bone name; the importer may not rename the hero rig.
			mapped += 1
		elif profile_name in REQUIRED_PROFILE_BONES:
			missing.append(profile_name)
	print("Hero skeleton: ", skeleton.get_bone_count(), " bones; humanoid roles mapped: ", mapped)
	if not missing.is_empty():
		push_error("Hero rig is missing required mappings: " + ", ".join(missing) + ". No import settings were applied.")
		return null
	return bone_map

func _build_mixamo_bone_map(skeleton: Skeleton3D) -> BoneMap:
	var profile := SkeletonProfileHumanoid.new()
	var bone_map := BoneMap.new()
	bone_map.set_profile(profile)
	var mapped := 0
	var seen: Dictionary = {}
	for i in range(skeleton.get_bone_count()):
		var original := String(skeleton.get_bone_name(i))
		var stripped := original
		if stripped.begins_with("mixamorig:"):
			stripped = stripped.trim_prefix("mixamorig:")
		elif stripped.begins_with("mixamorig_"):
			stripped = stripped.trim_prefix("mixamorig_")
		if not MIXAMO_TO_PROFILE.has(stripped):
			continue
		var profile_name: String = MIXAMO_TO_PROFILE[stripped]
		if profile.find_bone(profile_name) < 0 or seen.has(profile_name):
			continue
		bone_map.set_skeleton_bone_name(profile_name, original)
		seen[profile_name] = true
		mapped += 1
	var missing: PackedStringArray = []
	for profile_name in REQUIRED_PROFILE_BONES:
		if not seen.has(profile_name):
			missing.append(profile_name)
	print("Mixamo source skeleton: ", skeleton.get_bone_count(), " bones; humanoid roles mapped: ", mapped)
	if not missing.is_empty():
		push_error("Mixamo source is missing required bones: " + ", ".join(missing))
		return null
	return bone_map

func _configure_import(source_path: String, bone_map_path: String, skeleton_path: String) -> Error:
	var import_path := source_path + ".import"
	if not FileAccess.file_exists(import_path):
		push_error("Missing import settings: " + import_path)
		return ERR_FILE_NOT_FOUND
	var bone_map := load(bone_map_path) as BoneMap
	if bone_map == null:
		push_error("Could not load BoneMap: " + bone_map_path)
		return ERR_CANT_OPEN
	var config := ConfigFile.new()
	var err := config.load(ProjectSettings.globalize_path(import_path))
	if err != OK:
		push_error("Could not read import settings: " + import_path)
		return err
	# Godot 4.7 stores retarget settings per Skeleton3D under params/_subresources/nodes.
	# Writing these as top-level params silently leaves the rig unretargeted.
	var subresources: Dictionary = config.get_value("params", "_subresources", {})
	var node_settings: Dictionary = subresources.get("nodes", {})
	var import_node_key := "PATH:" + skeleton_path
	var skeleton_options: Dictionary = node_settings.get(import_node_key, {})
	skeleton_options["retarget/bone_map"] = bone_map_path
	for key in IMPORT_OPTIONS:
		skeleton_options[key] = IMPORT_OPTIONS[key]
	# Correct the custom/Rigify-style target rest silhouette; leave Mixamo's standard T-pose untouched.
	var is_hero := source_path == HERO_SOURCE
	skeleton_options["retarget/rest_fixer/fix_silhouette/enable"] = is_hero
	if is_hero:
		skeleton_options["retarget/rest_fixer/fix_silhouette/threshold"] = 15.0
		skeleton_options["retarget/rest_fixer/fix_silhouette/filter"] = [&"LeftFoot", &"RightFoot", &"LeftToes", &"RightToes"]
	node_settings[import_node_key] = skeleton_options
	subresources["nodes"] = node_settings
	config.set_value("params", "_subresources", subresources)
	err = config.save(ProjectSettings.globalize_path(import_path))
	if err != OK:
		push_error("Could not save import settings: " + import_path)
	return err

func _extract_library(target_skeleton_path: String) -> AnimationLibrary:
	var library := AnimationLibrary.new()
	for clip_key in CLIPS:
		var path: String = CLIPS[clip_key]
		var instance := _instantiate_scene(path)
		if instance == null:
			push_error("Cannot reload imported animation: " + path)
			return null
		var player := _find_animation_player(instance)
		if player == null:
			instance.free()
			push_error("No AnimationPlayer in imported clip: " + path)
			return null
		var found: Animation = null
		for library_name in player.get_animation_library_list():
			var source_library := player.get_animation_library(library_name)
			if source_library == null:
				continue
			for animation_name in source_library.get_animation_list():
				var candidate := source_library.get_animation(animation_name)
				if candidate != null and candidate.get_track_count() > 0:
					found = candidate.duplicate(true) as Animation
					break
			if found != null:
				break
		instance.free()
		if found == null:
			push_error("No animation tracks found in: " + path)
			return null
		_rewrite_bone_track_paths(found, target_skeleton_path)
		_strip_horizontal_root_motion(found)
		found.loop_mode = Animation.LOOP_LINEAR if clip_key in ["idle", "walk", "run"] else Animation.LOOP_NONE
		var add_error := library.add_animation(StringName(clip_key), found)
		if add_error != OK:
			push_error("Could not add clip " + String(clip_key) + " to AnimationLibrary.")
			return null
	return library

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null

func _rewrite_bone_track_paths(animation: Animation, target_skeleton_path: String) -> void:
	# Convert Mixamo bone names -> humanoid profile roles -> actual imported hero
	# bone names. Iterate backwards because invalid/finger tracks are removed.
	for track_index in range(animation.get_track_count() - 1, -1, -1):
		var track_type := animation.track_get_type(track_index)
		if track_type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var old_path := animation.track_get_path(track_index)
		if old_path.get_subname_count() == 0:
			# Root-node transform tracks must not override CharacterBody3D movement.
			animation.remove_track(track_index)
			continue
		var source_bone := String(old_path.get_subname(0))
		var normalized := source_bone
		if normalized.begins_with("mixamorig_"):
			normalized = normalized.trim_prefix("mixamorig_")
		elif normalized.begins_with("mixamorig:"):
			normalized = normalized.trim_prefix("mixamorig:")
		var profile_role := ""
		if MIXAMO_TO_PROFILE.has(normalized):
			profile_role = String(MIXAMO_TO_PROFILE[normalized])
		elif HERO_BONE_ALIASES.has(normalized):
			profile_role = normalized
		if profile_role.is_empty() or not HERO_BONE_ALIASES.has(profile_role):
			push_warning("Removing animation track with unmapped humanoid bone: " + source_bone)
			animation.remove_track(track_index)
			continue
		var hero_bone := String(_hero_actual_bones.get(profile_role, ""))
		if hero_bone.is_empty():
			push_warning("Removing animation track without a target hero bone for role: " + profile_role)
			animation.remove_track(track_index)
			continue
		animation.track_set_path(track_index, NodePath(target_skeleton_path + ":" + hero_bone))

func _strip_horizontal_root_motion(animation: Animation) -> void:
	# Mixamo Hips is renamed to the actual Male Adult 04 pelvis bone during
	# retargeting. CharacterBody3D owns world movement, so preserve the first
	# imported pelvis offset and lock X, Y and Z. Leaving Y animated can lift
	# the skinned mesh away from its collision capsule (the reported flying bug).
	var hero_hips_name := String(_hero_actual_bones.get("Hips", "")).to_lower()
	for track_index in range(animation.get_track_count()):
		if animation.track_get_type(track_index) != Animation.TYPE_POSITION_3D:
			continue
		var path := animation.track_get_path(track_index)
		if path.get_subname_count() == 0:
			continue
		var bone_name := String(path.get_subname(0)).to_lower()
		if bone_name not in ["hips", "root", "root.x", "bip01 pelvis", "bip01 hips", "mixamorig_hips"] and bone_name != hero_hips_name:
			continue
		var key_count := animation.track_get_key_count(track_index)
		if key_count == 0:
			continue
		var first: Vector3 = animation.track_get_key_value(track_index, 0)
		for key_index in range(key_count):
			animation.track_set_key_value(track_index, key_index, first)

func _save_resource(resource: Resource, path: String) -> Error:
	var absolute_dir := ProjectSettings.globalize_path(path.get_base_dir())
	if not DirAccess.dir_exists_absolute(absolute_dir):
		var dir_error := DirAccess.make_dir_recursive_absolute(absolute_dir)
		if dir_error != OK:
			return dir_error
	return ResourceSaver.save(resource, path)
