extends SceneTree

const PLAYER_SCENE := "res://scenes/player.tscn"
const REQUIRED_CLIPS := ["idle", "start_walk", "walk", "run", "jump"]
const REQUIRED_BONES := [
	"Bip01 Pelvis", "Bip01 Spine", "Bip01 Spine1", "Bip01 Head",
	"Bip01 L UpperArm", "Bip01 R UpperArm", "Bip01 L Thigh", "Bip01 R Thigh"
]

func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("MALE ADULT 04 RETARGET FAIL: " + message)
	quit(1)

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
		_fail("Could not load active player scene.")
		return
	var player := packed.instantiate()
	root.add_child(player)
	await process_frame

	var bridge := player.get_node_or_null("MixamoBridge") as MixamoBridge
	if bridge == null or not bridge.is_ready():
		_fail("Active player has no ready MixamoBridge or the generated animation library is missing.")
		return
	var skeleton := _find_skeleton(player)
	if skeleton == null or skeleton.get_bone_count() < 60:
		_fail("Active Male Adult 04 Skeleton3D is missing or incomplete.")
		return

	for bone_name in REQUIRED_BONES:
		if skeleton.find_bone(bone_name) < 0:
			_fail("Expected Male Adult 04 bone is missing: " + bone_name)
			return

	var animation_player := bridge.animation_player
	var animation_root := animation_player.get_node(animation_player.root_node)
	var target_path := String(animation_root.get_path_to(skeleton))
	var hips_name := "Bip01 Pelvis"
	for clip_name in REQUIRED_CLIPS:
		if not bridge.native_library.has_animation(clip_name):
			_fail("Generated clip is missing: " + clip_name)
			return
		var animation := bridge.native_library.get_animation(clip_name)
		var bone_tracks := 0
		for track_index in range(animation.get_track_count()):
			var track_type := animation.track_get_type(track_index)
			if track_type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				continue
			var path := animation.track_get_path(track_index)
			if path.get_subname_count() == 0:
				continue
			bone_tracks += 1
			var bone_name := String(path.get_subname(0))
			if skeleton.find_bone(bone_name) < 0:
				_fail("%s targets missing skin bone '%s'." % [clip_name, bone_name])
				return
			if String(path.get_concatenated_names()) != target_path:
				_fail("%s targets '%s', expected '%s'." % [clip_name, String(path.get_concatenated_names()), target_path])
				return
			if track_type == Animation.TYPE_POSITION_3D and bone_name == hips_name:
				var key_count := animation.track_get_key_count(track_index)
				if key_count > 1:
					var first: Vector3 = animation.track_get_key_value(track_index, 0)
					for key_index in range(1, key_count):
						var value: Vector3 = animation.track_get_key_value(track_index, key_index)
						if value.distance_to(first) > 0.0001:
							_fail("%s still contains pelvis translation/root motion." % clip_name)
							return
		if bone_tracks < 12:
			_fail("%s has only %d mapped skeletal tracks." % [clip_name, bone_tracks])
			return
		print("Verified %s: %d tracks bound to active Male Adult 04 skeleton." % [clip_name, bone_tracks])

	print("MALE ADULT 04 RETARGET PASS: geometry scene, skeleton names, skin-bone tracks, five clips and grounded pelvis verified.")
	player.queue_free()
	quit(0)
