extends SceneTree

const PLAYER_SCENE := "res://scenes/player.tscn"
const REQUIRED_STATES := ["idle", "walk", "run"]

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("HERO RUNTIME TEST FAIL: " + message)
	quit(1)

func _find_clip(player: AnimationPlayer, state: String) -> StringName:
	for clip_name in player.get_animation_list():
		var key := String(clip_name).to_lower()
		if key.contains(state):
			return clip_name
	return &""

func _run() -> void:
	var packed := load(PLAYER_SCENE) as PackedScene
	if packed == null:
		_fail("Could not load " + PLAYER_SCENE)
		return

	var player := packed.instantiate()
	root.add_child(player)
	await process_frame
	player.set_physics_process(false)

	var animation_player := player.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player == null:
		_fail("Male Adult 04 embedded AnimationPlayer missing")
		return
	var skeleton := player.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or skeleton.get_bone_count() < 60:
		_fail("Male Adult 04 skeleton missing or incomplete")
		return

	for state in REQUIRED_STATES:
		var clip := _find_clip(animation_player, state)
		if clip == &"":
			_fail("Male Adult 04 clip missing: " + state)
			return
		animation_player.play(clip)
		await process_frame
		if not animation_player.is_playing() or animation_player.current_animation != clip:
			_fail("Embedded animation did not start: " + String(clip))
			return
		print("Male Adult 04 runtime animation passed: ", clip)

	var preview_camera := player.find_child("PreviewCamera", true, false)
	if preview_camera != null:
		_fail("Preview-only camera was not removed from gameplay")
		return

	print("HERO RUNTIME TEST PASS: Male Adult 04 idle, walk and run play on the active player scene.")
	quit(0)
