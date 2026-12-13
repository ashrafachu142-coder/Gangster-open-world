extends SceneTree

const PLAYER_SCENE := "res://scenes/player.tscn"
const REQUIRED_CLIPS := ["idle", "walk", "run", "jump"]

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("HERO RUNTIME TEST FAIL: " + message)
	quit(1)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _run() -> void:
	var packed := load(PLAYER_SCENE) as PackedScene
	if packed == null:
		_fail("Could not load " + PLAYER_SCENE)
		return
	var player := packed.instantiate()
	root.add_child(player)
	await process_frame
	player.set_physics_process(false)

	var bridge := player.get_node_or_null("MixamoBridge") as MixamoBridge
	if bridge == null or not bridge.is_ready():
		_fail("Male Adult 04 MixamoBridge is missing or not ready.")
		return
	var skeleton := _find_skeleton(player)
	if skeleton == null or skeleton.get_bone_count() < 60:
		_fail("Male Adult 04 skin skeleton is missing or incomplete.")
		return

	var animation_player := bridge.animation_player
	for clip in REQUIRED_CLIPS:
		var full_name := "humanoid/" + clip
		if not animation_player.has_animation(full_name):
			_fail("Missing generated animation: " + full_name)
			return
		animation_player.play(full_name)
		await process_frame
		if not animation_player.is_playing() or animation_player.current_animation != full_name:
			_fail("Animation did not start on the active Male Adult 04: " + clip)
			return
		print("Male Adult 04 runtime animation passed: ", full_name)

	var preview_camera := player.find_child("PreviewCamera", true, false)
	if preview_camera != null:
		_fail("Preview-only camera was not removed from gameplay.")
		return
	print("HERO RUNTIME TEST PASS: Male Adult 04 idle, walk, run and jump play through MixamoBridge.")
	player.queue_free()
	quit(0)
