extends SceneTree
## Reports the active 184MB hero rig and any animation clips imported with it.

const HERO_PATH := "res://assets/models/candidates/realistic-man-test.glb"

func _initialize() -> void:
	call_deferred("_inspect")

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _inspect_players(node: Node) -> void:
	if node is AnimationPlayer:
		var player := node as AnimationPlayer
		print("ANIMATION_PLAYER: ", player.get_path())
		for clip in player.get_animation_list():
			var animation := player.get_animation(clip)
			print("CLIP: ", clip, " | tracks=", animation.get_track_count(), " | length=", animation.length)
	for child in node.get_children():
		_inspect_players(child)

func _inspect() -> void:
	print("\n=== REALISTIC MAN HERO RIG REPORT ===")
	print("Hero source: ", HERO_PATH)
	var packed := load(HERO_PATH) as PackedScene
	if packed == null:
		push_error("HERO REPORT FAIL: GLB is not imported as a PackedScene. Run Godot editor import first.")
		quit(1)
		return
	var hero := packed.instantiate()
	var skeleton := _find_skeleton(hero)
	if skeleton == null:
		push_error("HERO REPORT FAIL: no Skeleton3D found.")
		hero.free()
		quit(1)
		return
	print("Skeleton path: ", hero.get_path_to(skeleton))
	print("Bone count: ", skeleton.get_bone_count())
	for index in range(skeleton.get_bone_count()):
		print("BONE ", index, ": ", skeleton.get_bone_name(index))
	_inspect_players(hero)
	print("=== END HERO RIG REPORT ===")
	hero.free()
	quit(0)
