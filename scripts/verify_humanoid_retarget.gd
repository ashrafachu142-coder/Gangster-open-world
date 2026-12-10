extends SceneTree

const LIBRARY_PATH := "res://animations/player_humanoid.tres"
const HERO_PATH := "res://assets/models/candidates/realistic-man-test.glb"
const REQUIRED_CLIPS := ["idle", "start_walk", "walk", "run", "jump"]

func _initialize() -> void:
	call_deferred("_verify")

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _verify() -> void:
	var library := load(LIBRARY_PATH) as AnimationLibrary
	if library == null:
		push_error("RETARGET VALIDATION FAIL: AnimationLibrary missing/unreadable.")
		quit(1)
		return
	var hero_scene := load(HERO_PATH) as PackedScene
	if hero_scene == null:
		push_error("RETARGET VALIDATION FAIL: hero GLB did not import as PackedScene.")
		quit(1)
		return
	var hero := hero_scene.instantiate()
	var skeleton := _find_skeleton(hero)
	if skeleton == null:
		push_error("RETARGET VALIDATION FAIL: hero has no Skeleton3D.")
		hero.free()
		quit(1)
		return
	var target_path := String(hero.get_path_to(skeleton))
	var failures := 0
	for clip_name in REQUIRED_CLIPS:
		if not library.has_animation(clip_name):
			push_error("Missing required clip: " + clip_name)
			failures += 1
			continue
		var animation := library.get_animation(clip_name)
		var bone_tracks := 0
		for i in range(animation.get_track_count()):
			var track_type := animation.track_get_type(i)
			if track_type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				continue
			var path := animation.track_get_path(i)
			if path.get_subname_count() == 0:
				continue
			bone_tracks += 1
			var bone_name := String(path.get_subname(0))
			if skeleton.find_bone(bone_name) < 0:
				push_error("%s targets missing hero bone '%s' (%s)" % [clip_name, bone_name, String(path)])
				failures += 1
			if String(path.get_concatenated_names()) != target_path:
				push_error("%s track targets wrong node '%s'; expected '%s'" % [clip_name, String(path.get_concatenated_names()), target_path])
				failures += 1
		if bone_tracks < 12:
			push_error("%s has only %d skeletal tracks; expected at least 12." % [clip_name, bone_tracks])
			failures += 1
		else:
			print("Validated clip ", clip_name, ": ", bone_tracks, " skeletal tracks.")
	hero.free()
	if failures > 0:
		push_error("RETARGET VALIDATION FAIL: %d issue(s)." % failures)
		quit(1)
	else:
		print("RETARGET VALIDATION PASS: all five clips target real bones in the hero skeleton.")
		quit(0)
