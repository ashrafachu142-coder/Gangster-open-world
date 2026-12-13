extends SceneTree

const PLAYER_SCENE := "res://scenes/player.tscn"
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
	var packed := load(PLAYER_SCENE) as PackedScene
	if packed == null:
		push_error("MALE ADULT 04 VALIDATION FAIL: active player scene did not load.")
		quit(1)
		return

	var player := packed.instantiate()
	root.add_child(player)
	await process_frame

	var skeleton := _find_skeleton(player)
	var bridge := player.get_node_or_null("MixamoBridge")
	var animation_player: AnimationPlayer = null
	if bridge != null:
		animation_player = bridge.get_node_or_null("StableAnimationPlayer") as AnimationPlayer

	var failures := 0
	if skeleton == null:
		push_error("FAIL: active Male Adult 04 scene has no Skeleton3D.")
		failures += 1
	elif skeleton.get_bone_count() < 60:
		push_error("FAIL: expected the Male Adult 04 Biped skeleton; found %d bones." % skeleton.get_bone_count())
		failures += 1
	else:
		print("PASS: active hero skeleton has ", skeleton.get_bone_count(), " bones.")

	if bridge == null or animation_player == null:
		push_error("FAIL: MixamoBridge or StableAnimationPlayer is missing.")
		failures += 1
	elif not bridge.is_ready():
		push_error("FAIL: MixamoBridge did not load the generated humanoid animation library.")
		failures += 1
	else:
		var animation_root := animation_player.get_node(animation_player.root_node)
		var target_path := String(animation_root.get_path_to(skeleton))
		for clip_name in REQUIRED_CLIPS:
			var full_name := "humanoid/" + clip_name
			if not animation_player.has_animation(full_name):
				push_error("FAIL: missing retargeted clip " + full_name)
				failures += 1
				continue
			var animation := animation_player.get_animation(full_name)
			var bone_tracks := 0
			for track_index in range(animation.get_track_count()):
				if animation.track_get_type(track_index) not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
					continue
				var path := animation.track_get_path(track_index)
				if path.get_subname_count() == 0:
					continue
				var bone_name := String(path.get_subname(0))
				if skeleton.find_bone(bone_name) < 0:
					push_error("%s targets missing Male Adult 04 bone '%s'." % [full_name, bone_name])
					failures += 1
				if String(path.get_concatenated_names()) != target_path:
					push_error("%s targets '%s'; expected '%s'." % [full_name, String(path.get_concatenated_names()), target_path])
					failures += 1
				if track_type == Animation.TYPE_POSITION_3D and bone_name.to_lower() in ["bip01 pelvis", "bip01 hips"]:
					var key_count := animation.track_get_key_count(track_index)
					if key_count > 1:
						var first: Vector3 = animation.track_get_key_value(track_index, 0)
						for key_index in range(1, key_count):
							var value: Vector3 = animation.track_get_key_value(track_index, key_index)
							if value.distance_to(first) > 0.0001:
								push_error("%s contains pelvis translation/root motion." % full_name)
								failures += 1
								break
				bone_tracks += 1
			if bone_tracks < 12:
				push_error("%s has only %d valid skeletal tracks." % [full_name, bone_tracks])
				failures += 1
			else:
				print("PASS: ", full_name, " -> ", bone_tracks, " skeletal tracks.")

	player.queue_free()
	if failures > 0:
		push_error("MALE ADULT 04 VALIDATION FAIL: %d issue(s)." % failures)
		quit(1)
	else:
		print("MALE ADULT 04 VALIDATION PASS: all five clips target the active Biped skeleton.")
		quit(0)
