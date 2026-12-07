extends Node3D
## Root scene orchestrator connecting Nallur city generation, environment controller, vehicles, player, camera, contracts, audio, and HUD.

@onready var city_builder: Node3D = $CityBuilder
@onready var env_ctrl: Node = $EnvironmentController
@onready var player: CharacterBody3D = $Player
@onready var camera_rig: Node3D = $FollowCamera
@onready var contract_mgr: Node3D = $ContractManager
@onready var audio_mgr: Node = $AudioManager
@onready var hud: Node = $HUD


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	city_builder.city_built.connect(_on_city_built)
	city_builder.build_city(self)

	player.set_camera_rig(camera_rig)
	hud.setup(camera_rig, audio_mgr)


func _on_city_built(asphalt_mat: StandardMaterial3D, streetlights: Array, sign_mats: Array, store_lights: Array) -> void:
	env_ctrl.setup_references(asphalt_mat, streetlights, sign_mats, store_lights)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and GameState.is_playing:
		hud.toggle_pause_menu()
		return

	if not GameState.is_playing or GameState.is_paused:
		return

	if event.is_action_pressed("cycle_time"):
		GameState.cycle_time_preset()
		GameState.play_sfx("ui_click")
	elif event.is_action_pressed("toggle_rain"):
		GameState.toggle_rain()
		GameState.play_sfx("ui_click")
	elif event.is_action_pressed("interact"):
		_handle_vehicle_interact()


func _handle_vehicle_interact() -> void:
	if is_instance_valid(GameState.active_vehicle):
		var veh := GameState.active_vehicle
		var side_offset := -veh.global_transform.basis.x * 2.1
		var exit_pos := veh.global_position + side_offset + Vector3(0.0, 0.2, 0.0)
		veh.set_occupied(false)
		player.exit_vehicle(exit_pos, veh.global_rotation.y)
	elif is_instance_valid(GameState.nearby_vehicle):
		var veh := GameState.nearby_vehicle
		veh.set_occupied(true)
		player.enter_vehicle(veh)
