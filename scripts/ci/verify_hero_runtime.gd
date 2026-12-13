extends SceneTree

const PLAYER_SCENE := "res://scenes/player.tscn"

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("HERO RUNTIME TEST FAIL: " + message)
	quit(1)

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
		_fail("Male Adult 04 animation bridge is not ready.")
		return
	var skeleton := player.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or skeleton.get_bone_count() < 60:
		_fail("Male Adult 04 skin skeleton is missing or incomplete.")
		return

	var ap := bridge.animation_player
	for clip in ["idle", "walk", "run", "jump"]:
		if not bridge.native_library.has_animation(clip):
			_fail("Missing generated clip: " + clip)
			return
		ap.play("humanoid/" + clip)
		await process_frame
		if not ap.is_playing() or ap.current_animation != "humanoid/" + clip:
			_fail("Animation did not start on the active hero: " + clip)
			return
		print("Male Adult 04 runtime animation passed: ", clip)

	var preview_camera := player.find_child("PreviewCamera", true, false)
	if preview_camera != null:
		_fail("Preview-only camera was not removed from gameplay.")
		return
	print("HERO RUNTIME TEST PASS: Male Adult 04 idle, walk, run and jump play through MixamoBridge.")
	player.queue_free()
	quit(0)
