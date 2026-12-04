extends Node3D
## Ambient pedestrian NPC patrolling Nallur sidewalks with smooth articulated walk cycle.

@export var walk_speed: float = 1.65
@export var shirt_color: Color = Color(0.72, 0.42, 0.22)

var _waypoints: Array[Vector3] = []
var _wp_idx: int = 0
var _phase: float = 0.0

var _hip: Node3D
var _torso: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _shin_l: Node3D
var _leg_r: Node3D
var _shin_r: Node3D


func setup_patrol(points: Array[Vector3], start_idx: int, speed: float, col: Color) -> void:
	_waypoints = points
	_wp_idx = start_idx % maxi(1, points.size())
	walk_speed = speed
	shirt_color = col
	if _waypoints.size() > 0:
		global_position = _waypoints[_wp_idx]
		_wp_idx = (_wp_idx + 1) % _waypoints.size()


func _ready() -> void:
	_phase = randf() * TAU
	var scene: PackedScene = load("res://assets/models/npc.glb")
	if scene:
		var model := scene.instantiate()
		add_child(model)
		_tint_jacket(model)
		_hip = model.find_child("Hip", true, false)
		_torso = model.find_child("Torso", true, false)
		_arm_l = model.find_child("ArmL", true, false)
		_arm_r = model.find_child("ArmR", true, false)
		_leg_l = model.find_child("LegL", true, false)
		_shin_l = model.find_child("ShinL", true, false)
		_leg_r = model.find_child("LegR", true, false)
		_shin_r = model.find_child("ShinR", true, false)


func _tint_jacket(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh and mi.mesh.get_surface_count() > 0:
			var mat := mi.mesh.surface_get_material(0)
			if mat is StandardMaterial3D and mat.resource_name == "Jacket":
				var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				sm.albedo_color = shirt_color
				mi.material_override = sm
	for child in node.get_children():
		_tint_jacket(child)


func _process(delta: float) -> void:
	if not GameState.is_playing or GameState.is_paused or _waypoints.is_empty():
		return

	var target := _waypoints[_wp_idx]
	var to_target := target - global_position
	to_target.y = 0.0
	var dist := to_target.length()
	if dist < 0.45:
		_wp_idx = (_wp_idx + 1) % _waypoints.size()
		return

	var dir := to_target / dist
	global_position += dir * walk_speed * delta
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 7.0, 0.0, 1.0))

	# Smooth walk cycle
	_phase += delta * walk_speed * 4.4
	var s := sin(_phase)
	var c := cos(_phase)
	if _hip:
		_hip.position.y = 0.92 + absf(c) * 0.03
	if _torso:
		_torso.rotation.y = -s * 0.07
	if _leg_l: _leg_l.rotation.x = s * 0.45
	if _leg_r: _leg_r.rotation.x = -s * 0.45
	if _shin_l: _shin_l.rotation.x = -maxf(0.0, -c * 0.55)
	if _shin_r: _shin_r.rotation.x = -maxf(0.0, c * 0.55)
	if _arm_l: _arm_l.rotation.x = -s * 0.35
	if _arm_r: _arm_r.rotation.x = s * 0.35
