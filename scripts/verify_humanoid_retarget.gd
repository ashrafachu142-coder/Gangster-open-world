extends SceneTree

const HERO_PATH := "res://assets/models/male_adult_04_player.tscn"
const REQUIRED_CLIPS := ["male04/idle", "male04/walk", "male04/run"]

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
	var hero_scene := load(HERO_PATH) as PackedScene
	if hero_scene == null:
		push_error("MALE ADULT 04 VALIDATION FAIL: player scene did not load.")
		quit(1)
		return
	var hero := hero_scene.instantiate()
	var skeleton := _find_skeleton(hero)
	var animation_player := hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if skeleton == null or animation_player == null:
		push_error("MALE ADULT 04 VALIDATION FAIL: skeleton or embedded AnimationPlayer missing.")
		hero.free()
		quit(1)
		return
	if skeleton.get_bone_count() < 60:
		push_error("MALE ADULT 04 VALIDATION FAIL: expected full humanoid skeleton, got %d bones." % skeleton.get_bone_count())
		hero.free()
		quit(1)
		return

	var animation_root := animation_player.get_node(animation_player.root_node)
	var target_path := String(animation_root.get_path_to(skeleton))
	var failures := 0
	for clip_name in REQUIRED_CLIPS:
		if not animation_player.has_animation(clip_name):
			push_error("Missing Male Adult 04 clip: " + clip_name)
			failures += 1
			continue
		var animation := animation_player.get_animation(clip_name)
		var bone_tracks := 0
		for i in range(animation.get_track_count()):
			if animation.track_get_type(i) not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				continue
			var path := animation.track_get_path(i)
			if path.get_subname_count() == 0:
				continue
			bone_tracks += 1
			var bone_name := String(path.get_subname(0))
			if skeleton.find_bone(bone_name) < 0:
				push_error("%s targets missing bone '%s'." % [clip_name, bone_name])
				failures += 1
			if String(path.get_concatenated_names()) != target_path:
				push_error("%s targets '%s'; expected '%s'." % [clip_name, String(path.get_concatenated_names()), target_path])
				failures += 1
		if bone_tracks < 12:
			push_error("%s has only %d skeletal tracks." % [clip_name, bone_tracks])
			failures += 1
		else:
			print("Validated Male Adult 04 clip ", clip_name, ": ", bone_tracks, " bone tracks.")

	hero.free()
	if failures > 0:
		push_error("MALE ADULT 04 VALIDATION FAIL: %d issue(s)." % failures)
		quit(1)
	else:
		print("MALE ADULT 04 VALIDATION PASS: idle, walk and run target the 80-bone skeleton.")
		quit(0)
