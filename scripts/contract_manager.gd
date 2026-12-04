extends Node3D
## Manages Nallur Syndicate exploration/delivery contracts and the glowing 3D waypoint beacon.

const CONTRACTS := [
	{"title": "Reach Lakshmi Electronics Drop (Nallur Bazaar)", "pos": Vector3(-8.2, 0.16, -8.2), "reward": 250},
	{"title": "Meet Informant at Cyber Tech Plaza", "pos": Vector3(8.2, 0.16, -8.2), "reward": 300},
	{"title": "Pick up Dispatch at Nallur Chai Stall", "pos": Vector3(-12.5, 0.16, 15.5), "reward": 250},
	{"title": "Inspect Raj Auto Works Dock", "pos": Vector3(8.2, 0.16, 8.2), "reward": 350},
	{"title": "Check North Bazaar Exchange Relay", "pos": Vector3(-44.0, 0.16, -44.0), "reward": 400},
	{"title": "Reach South Syndicate Harbor Gate", "pos": Vector3(44.0, 0.16, 44.0), "reward": 450},
]

var _beacon_root: Node3D
var _ring_mesh: MeshInstance3D
var _beam_mesh: MeshInstance3D
var _beacon_light: OmniLight3D


func _ready() -> void:
	_create_beacon()
	GameState.contract_updated.connect(_sync_to_current_contract)
	_sync_to_current_contract()


func _create_beacon() -> void:
	_beacon_root = Node3D.new()
	add_child(_beacon_root)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.92, 1.0, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.15, 0.92, 1.0)
	mat.emission_energy_multiplier = 2.2
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.4
	torus.outer_radius = 1.7
	torus.material = mat
	_ring_mesh.mesh = torus
	_ring_mesh.position = Vector3(0.0, 0.25, 0.0)
	_beacon_root.add_child(_ring_mesh)

	var beam_mat := mat.duplicate() as StandardMaterial3D
	beam_mat.albedo_color = Color(0.20, 0.88, 1.0, 0.14)
	beam_mat.emission = Color(0.20, 0.88, 1.0)
	beam_mat.emission_energy_multiplier = 1.15

	_beam_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.34
	cyl.height = 12.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	cyl.material = beam_mat
	_beam_mesh.mesh = cyl
	_beam_mesh.position = Vector3(0.0, 6.0, 0.0)
	_beacon_root.add_child(_beam_mesh)

	_beacon_light = OmniLight3D.new()
	_beacon_light.position = Vector3(0.0, 1.8, 0.0)
	_beacon_light.light_color = Color(0.25, 0.92, 1.0)
	_beacon_light.light_energy = 1.5
	_beacon_light.omni_range = 8.0
	_beacon_light.shadow_enabled = false
	_beacon_root.add_child(_beacon_light)


func _sync_to_current_contract() -> void:
	var idx := GameState.current_contract_idx % CONTRACTS.size()
	var c: Dictionary = CONTRACTS[idx]
	GameState.active_objective_pos = c["pos"]
	GameState.active_objective_title = c["title"]
	if _beacon_root:
		_beacon_root.global_position = c["pos"]


func _process(delta: float) -> void:
	if _beacon_root:
		_ring_mesh.rotation.y += delta * 1.6
		_beam_mesh.rotation.y -= delta * 0.8
		_ring_mesh.position.y = 0.28 + sin(Time.get_ticks_msec() * 0.004) * 0.12

	if not GameState.is_playing or GameState.is_paused:
		return

	var target_node: Node3D = GameState.active_vehicle if is_instance_valid(GameState.active_vehicle) else GameState.player
	if not is_instance_valid(target_node):
		return

	var dist := Vector2(target_node.global_position.x - GameState.active_objective_pos.x, target_node.global_position.z - GameState.active_objective_pos.z).length()
	if dist < 4.2:
		var idx := GameState.current_contract_idx % CONTRACTS.size()
		var reward: int = CONTRACTS[idx]["reward"]
		GameState.contracts_completed += 1
		GameState.current_contract_idx = (GameState.current_contract_idx + 1) % CONTRACTS.size()
		GameState.add_credits(reward)
		GameState.play_sfx("chime")
		GameState.contract_updated.emit()
