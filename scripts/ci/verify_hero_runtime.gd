extends SceneTree

const PLAYER_SCENE := "res://scenes/player.tscn"
const EXPECTED_PREFIX := "humanoid/"

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("HERO RUNTIME TEST FAIL: " + message)
	quit(1)

func _check_clip(bridge: MixamoBridge, player: AnimationPlayer, speed: float, sprinting: bool, jumping: bool, expected: String) -> bool:
	if not bridge.update_movement(speed, sprinting, jumping):
		_fail("Bridge rejected requested state: " + expected)
		return false
	await process_frame
	if not player.is_playing():
		_fail("AnimationPlayer is not playing for " + expected)
		return false
	if player.current_animation != EXPECTED_PREFIX + expected:
		_fail("Expected %s, got %s" % [EXPECTED_PREFIX + expected, player.current_animation])
		return false
	print("Runtime animation passed: ", expected)
	return true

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
		_fail("MixamoBridge missing or not ready")
		return

	var animation_player := bridge.get_node_or_null("RetargetedHumanoidPlayer") as AnimationPlayer
	if animation_player == null:
		_fail("Retargeted AnimationPlayer missing")
		return

	if not await _check_clip(bridge, animation_player, 0.0, false, false, "idle"):
		return

	# Clear the start-walk transition state so this smoke test can directly
	# verify the steady walking clip without waiting for an animation to finish.
	bridge.current_clip = ""
	if not await _check_clip(bridge, animation_player, 3.5, false, false, "walk"):
		return
	if not await _check_clip(bridge, animation_player, 8.0, true, false, "run"):
		return
	if not await _check_clip(bridge, animation_player, 0.0, false, true, "jump"):
		return

	print("HERO RUNTIME TEST PASS: idle, walk, run and jump play through MixamoBridge.")
	quit(0)
