extends RigidBody3D
## Four-point raycast suspension and tire-force controller for the player-driven Nallur vehicles.
## Keeps the public interaction API used by Player, HUD, GameState and FollowCamera.

@export_enum("sedan", "motorcycle", "rickshaw") var vehicle_type: String = "sedan"
@export var display_name: String = "Nallur Sedan"
@export var body_tint: Color = Color(0.14, 0.36, 0.52)

@export var sedan_mass: float = 1250.0
@export var suspension_rest: float = 0.24
@export var suspension_travel: float = 0.22
@export var spring_stiffness: float = 36000.0
@export var spring_damping: float = 5200.0
@export var tire_radius: float = 0.32
@export var tire_grip: float = 1.12
@export var lateral_damping: float = 1850.0
@export var engine_force_max: float = 8200.0
@export var brake_force_max: float = 19000.0
@export var max_forward_speed: float = 29.0
@export var max_reverse_speed: float = 8.0
@export var max_steer_angle: float = 0.48

var _speed: float = 0.0
var _steer_angle: float = 0.0
var _wheel_spin: float = 0.0
var _occupied: bool = false
var _model_root: Node3D
var _body_node: Node3D
var _wheel_fl: Node3D
var _wheel_fr: Node3D
var _wheel_fl_spin: Node3D
var _wheel_fr_spin: Node3D
var _wheel_rl_spin: Node3D
var _wheel_rr_spin: Node3D
var _wheel_base_rotations: Dictionary = {}
var _moto_steer: Node3D
var _moto_wf: Node3D
var _moto_wr: Node3D
var _wheel_rays: Array[RayCast3D] = []
var _wheel_local_points: Array[Vector3] = []
var _wheel_loads: Array[float] = []
var _headlights: Array[SpotLight3D] = []
var _brake_mats: Array[StandardMaterial3D] = []
var _engine_player: AudioStreamPlayer3D
var _gravity: float = 18.0


func _ready() -> void:
	_configure_stats()
	_spawn_model()
	_create_suspension_rays()
	GameState.vehicles.append(self)
	_setup_lights_and_audio()


func _exit_tree() -> void:
	GameState.vehicles.erase(self)


func get_speed() -> float:
	return _speed


func get_speed_kmh() -> int:
	return int(round(absf(_speed) * 3.6))


func set_occupied(occ: bool) -> void:
	_occupied = occ
	if _engine_player:
		if occ:
			if not _engine_player.playing:
				_engine_player.play()
		else:
			_engine_player.stop()
	_update_lights()


func _configure_stats() -> void:
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		push_error("Vehicle requires CollisionShape3D.")
		return
	var box := BoxShape3D.new()
	mass = sedan_mass
	linear_damp = 0.16
	angular_damp = 1.9
	can_sleep = false
	continuous_cd = true
	center_of_mass_mode = 1
	center_of_mass = Vector3(0.0, 0.43, 0.0)
	match vehicle_type:
		"motorcycle":
			display_name = "Street Motorcycle"
			mass = 230.0
			max_forward_speed = 27.0
			max_reverse_speed = 4.0
			engine_force_max = 3600.0
			brake_force_max = 6200.0
			max_steer_angle = 0.55
			tire_radius = 0.31
			spring_stiffness = 12000.0
			spring_damping = 1800.0
			box.size = Vector3(0.72, 1.05, 2.0)
			col.position = Vector3(0, 0.60, 0)
		"rickshaw":
			display_name = "Nallur Auto-Rickshaw"
			mass = 520.0
			max_forward_speed = 19.0
			max_reverse_speed = 5.5
			engine_force_max = 4300.0
			brake_force_max = 8500.0
			max_steer_angle = 0.50
			tire_radius = 0.24
			spring_stiffness = 19000.0
			spring_damping = 2700.0
			box.size = Vector3(1.30, 1.45, 2.55)
			col.position = Vector3(0, 0.73, 0)
		_:
			display_name = "Mercedes-AMG GT3"
			box.size = Vector3(1.76, 1.14, 4.15)
			col.position = Vector3(0, 0.78, 0)
	col.shape = box


func _create_suspension_rays() -> void:
	var points: Array[Vector3] = []
	match vehicle_type:
		"motorcycle":
			points = [Vector3(0, 0.31, -0.72), Vector3(0, 0.31, 0.68)]
		"rickshaw":
			points = [Vector3(0, 0.24, -0.92), Vector3(-0.64, 0.24, 0.78), Vector3(0.64, 0.24, 0.78)]
		_:
			points = [
				Vector3(-0.88, 0.33, -1.32), Vector3(0.88, 0.33, -1.32),
				Vector3(-0.88, 0.33, 1.30), Vector3(0.88, 0.33, 1.30)
			]
	# When the imported model exposes wheel pivots, place the suspension rays at
	# the actual visual wheel hubs instead of relying on generic sedan dimensions.
	if vehicle_type == "motorcycle" and _moto_wf != null and _moto_wr != null:
		points = [_wheel_hub_local(_moto_wf), _wheel_hub_local(_moto_wr)]
	elif vehicle_type == "sedan" and _wheel_fl != null and _wheel_fr != null and _wheel_rl_spin != null and _wheel_rr_spin != null:
		points = [
			_wheel_hub_local(_wheel_fl), _wheel_hub_local(_wheel_fr),
			_wheel_hub_local(_wheel_rl_spin), _wheel_hub_local(_wheel_rr_spin)
		]
	_wheel_local_points = points
	_wheel_loads.resize(points.size())
	for i in range(points.size()):
		var ray := RayCast3D.new()
		ray.name = "SuspensionRay_%02d" % i
		ray.position = points[i] + Vector3.UP * 0.15
		ray.target_position = Vector3(0, -(suspension_rest + suspension_travel + tire_radius + 0.12), 0)
		ray.collision_mask = 1
		ray.enabled = true
		ray.add_exception(self)
		add_child(ray)
		_wheel_rays.append(ray)


func _spawn_model() -> void:
	var path := "res://assets/models/car_sedan.glb"
	if vehicle_type == "motorcycle":
		path = "res://assets/models/motorcycle.glb"
	elif vehicle_type == "rickshaw":
		path = "res://assets/models/auto_rickshaw.glb"
	var scene: PackedScene = load(path)
	if scene:
		_model_root = scene.instantiate()
		_model_root.name = "VehicleVisual"
		add_child(_model_root)
		if path.ends_with("car_sedan.glb"):
			_model_root.rotation.y = PI / 2.0
		## Imported vehicle GLBs are authored with their front toward -Z, matching this controller.
		_body_node = _model_root.find_child("Body", true, false)
		if _body_node == null:
			_body_node = _model_root.find_child("Frame", true, false)
		if vehicle_type == "motorcycle":
			_moto_steer = _model_root.find_child("SteerPivot", true, false)
			_moto_wf = _model_root.find_child("WheelFront", true, false)
			_moto_wr = _model_root.find_child("WheelRear", true, false)
		else:
			# GLB exporters often rename wheel nodes. Resolve common naming variants
			# instead of silently leaving the Mercedes wheels visually frozen.
			_wheel_fl = _find_model_node(_model_root, ["WheelFL", "Wheel_Front_Left", "FrontLeftWheel", "WheelFrontLeft", "Wheel_LF", "FrontLeftTire", "TireFrontLeft", "TyreFrontLeft", "Wheel_FL"])
			_wheel_fr = _find_model_node(_model_root, ["WheelFR", "Wheel_Front_Right", "FrontRightWheel", "WheelFrontRight", "Wheel_RF", "FrontRightTire", "TireFrontRight", "TyreFrontRight", "Wheel_FR"])
			_wheel_fl_spin = _find_model_node(_model_root, ["WheelFL_Spin", "Wheel_Front_Left_Spin", "FrontLeftWheelSpin", "WheelFrontLeftSpin", "Wheel_FL_Spin"])
			_wheel_fr_spin = _find_model_node(_model_root, ["WheelFR_Spin", "Wheel_Front_Right_Spin", "FrontRightWheelSpin", "WheelFrontRightSpin", "Wheel_FR_Spin"])
			_wheel_rl_spin = _find_model_node(_model_root, ["WheelRL_Spin", "Wheel_Rear_Left_Spin", "RearLeftWheelSpin", "WheelRearLeftSpin", "RearLeftTire", "TireRearLeft", "TyreRearLeft", "Wheel_RL"])
			_wheel_rr_spin = _find_model_node(_model_root, ["WheelRR_Spin", "Wheel_Rear_Right_Spin", "RearRightWheelSpin", "WheelRearRightSpin", "RearRightTire", "TireRearRight", "TyreRearRight", "Wheel_RR"])
			# If the asset has a single pivot per wheel, use it for both steering/spin.
			if _wheel_fl_spin == null:
				_wheel_fl_spin = _wheel_fl
			if _wheel_fr_spin == null:
				_wheel_fr_spin = _wheel_fr
			if _wheel_rl_spin == null:
				_wheel_rl_spin = _find_model_node(_model_root, ["WheelRL", "Wheel_Rear_Left", "RearLeftWheel", "WheelRearLeft", "Wheel_LR"])
			if _wheel_rr_spin == null:
				_wheel_rr_spin = _find_model_node(_model_root, ["WheelRR", "Wheel_Rear_Right", "RearRightWheel", "WheelRearRight", "Wheel_RR"])
			if _wheel_fl == null or _wheel_fr == null or _wheel_rl_spin == null or _wheel_rr_spin == null:
				_discover_wheels_by_geometry()
				if _wheel_fl == null or _wheel_fr == null or _wheel_rl_spin == null or _wheel_rr_spin == null:
					push_warning("GLB wheel pivots could not all be resolved; physical suspension remains enabled.")
				else:
					print("Auto-resolved wheel pivots: ", _wheel_fl.name, ", ", _wheel_fr.name, ", ", _wheel_rl_spin.name, ", ", _wheel_rr_spin.name)
			else:
				print("Mercedes wheel nodes resolved: FL=", _wheel_fl.name, " FR=", _wheel_fr.name, " RL=", _wheel_rl_spin.name, " RR=", _wheel_rr_spin.name)
		# Normalize imported GLB forward axis against explicit front/rear wheel labels.
		# Exporters may deliver the AMG facing +Z while this controller drives -Z.
		_normalize_model_forward_from_wheels()
		_capture_wheel_base_rotations()
		_apply_tint_and_collect_taillights(_model_root)


func _normalize_model_forward_from_wheels() -> void:
	if vehicle_type != "sedan" or _model_root == null:
		return
	if _wheel_fl == null or _wheel_fr == null or _wheel_rl_spin == null or _wheel_rr_spin == null:
		return
	var front_z := (to_local(_wheel_fl.global_position).z + to_local(_wheel_fr.global_position).z) * 0.5
	var rear_z := (to_local(_wheel_rl_spin.global_position).z + to_local(_wheel_rr_spin.global_position).z) * 0.5
	# Front axle is expected toward local -Z in the vehicle controller.
	if front_z > rear_z:
		_model_root.rotate_y(PI)
		print("Mercedes GLB forward axis corrected (180-degree visual-root rotation).")
	else:
		print("Mercedes GLB forward axis verified: front toward -Z.")


func _discover_wheels_by_geometry() -> void:
	# Fallback for exporter-renamed wheel pivots: choose four distinct nodes
	# named wheel/tire/tyre by their nearest vehicle-local corner positions.
	var candidates: Array[Node3D] = []
	_collect_wheel_candidates(_model_root, candidates)
	var unique: Array[Node3D] = []
	for candidate in candidates:
		var p := to_local(candidate.global_position)
		var duplicate := false
		for existing in unique:
			if to_local(existing.global_position).distance_to(p) < 0.18:
				duplicate = true
				break
		if not duplicate:
			unique.append(candidate)
	if unique.size() < 4:
		return
	var targets := [Vector3(-0.8, 0.0, -1.25), Vector3(0.8, 0.0, -1.25), Vector3(-0.8, 0.0, 1.25), Vector3(0.8, 0.0, 1.25)]
	var selected: Array[Node3D] = []
	for target in targets:
		var best: Node3D = null
		var best_score := INF
		for candidate in unique:
			if candidate in selected:
				continue
			var p := to_local(candidate.global_position)
			var score := Vector2(p.x - target.x, p.z - target.z).length()
			if score < best_score:
				best_score = score
				best = candidate
		if best == null:
			return
		selected.append(best)
	_wheel_fl = selected[0]
	_wheel_fr = selected[1]
	_wheel_fl_spin = _wheel_fl
	_wheel_fr_spin = _wheel_fr
	_wheel_rl_spin = selected[2]
	_wheel_rr_spin = selected[3]


func _collect_wheel_candidates(node: Node, output: Array[Node3D]) -> void:
	for child in node.get_children():
		if child is Node3D:
			var key := _normalize_node_name(String(child.name))
			if (key.contains("wheel") or key.contains("tire") or key.contains("tyre")) and not (key.contains("spin") or key.contains("rot")):
				output.append(child as Node3D)
		_collect_wheel_candidates(child, output)


func _wheel_hub_local(wheel: Node3D) -> Vector3:
	var point := to_local(wheel.global_position)
	# Keep the suspension ray origin near the hub, even if a GLB pivot has
	# a small vertical offset from the wheel centre.
	point.y = clampf(point.y, 0.12, 0.85)
	return point


func _capture_wheel_base_rotations() -> void:
	_wheel_base_rotations.clear()
	for wheel in [_wheel_fl, _wheel_fr, _wheel_fl_spin, _wheel_fr_spin, _wheel_rl_spin, _wheel_rr_spin, _moto_steer, _moto_wf, _moto_wr]:
		if wheel is Node3D:
			_wheel_base_rotations[wheel.get_instance_id()] = wheel.rotation


func _apply_wheel_rotation(wheel: Node3D, steer_angle: float, spin_angle: float) -> void:
	if not is_instance_valid(wheel):
		return
	var base_euler: Vector3 = _wheel_base_rotations.get(wheel.get_instance_id(), wheel.rotation)
	var base_rotation := Basis.from_euler(base_euler).get_rotation_quaternion()
	var steer_rotation := Quaternion(Vector3.UP, steer_angle)
	var spin_rotation := Quaternion(Vector3.RIGHT, spin_angle)
	wheel.rotation = (base_rotation * steer_rotation * spin_rotation).get_euler()


func _find_model_node(root: Node, aliases: Array) -> Node3D:
	var wanted: Array[String] = []
	for alias in aliases:
		wanted.append(_normalize_node_name(str(alias)))
	return _find_model_node_recursive(root, wanted)


func _find_model_node_recursive(node: Node, wanted: Array[String]) -> Node3D:
	var normalized := _normalize_node_name(str(node.name))
	if normalized in wanted and node is Node3D:
		return node as Node3D
	for child in node.get_children():
		var found := _find_model_node_recursive(child, wanted)
		if found != null:
			return found
	return null


func _normalize_node_name(value: String) -> String:
	return value.to_lower().replace("_", "").replace("-", "").replace(" ", "")


func _apply_tint_and_collect_taillights(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh and mi.mesh.get_surface_count() > 0:
			var mat := mi.mesh.surface_get_material(0)
			if mat is StandardMaterial3D:
				if mat.resource_name in ["CarPaint", "MotoPaint"]:
					var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					sm.albedo_color = body_tint
					mi.material_override = sm
				elif "TailLight" in node.name or mat.resource_name in ["Taillight", "MotoTL", "AutoTL"]:
					var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					sm.emission_enabled = true
					sm.emission = Color(0.95, 0.08, 0.05)
					sm.emission_energy_multiplier = 0.4
					mi.material_override = sm
					_brake_mats.append(sm)
	for child in node.get_children():
		_apply_tint_and_collect_taillights(child)


func _setup_lights_and_audio() -> void:
	var hl_offsets := [Vector3(-0.55, 0.65, -2.05), Vector3(0.55, 0.65, -2.05)]
	if vehicle_type == "motorcycle":
		hl_offsets = [Vector3(0.0, 0.84, -0.70)]
	elif vehicle_type == "rickshaw":
		hl_offsets = [Vector3(0.0, 0.66, -1.18)]
	for off in hl_offsets:
		var spot := SpotLight3D.new()
		spot.position = off
		spot.light_color = Color(1.0, 0.94, 0.80)
		spot.light_energy = 2.6
		spot.spot_range = 24.0
		spot.spot_angle = 36.0
		spot.spot_attenuation = 1.4
		spot.shadow_enabled = false
		spot.visible = false
		add_child(spot)
		_headlights.append(spot)
	_engine_player = AudioStreamPlayer3D.new()
	var eng_path := "res://assets/audio/engine_moto.wav" if vehicle_type == "motorcycle" else "res://assets/audio/engine_car.wav"
	var stream := load(eng_path)
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	_engine_player.stream = stream
	_engine_player.volume_db = -8.0
	_engine_player.max_distance = 35.0
	add_child(_engine_player)
	GameState.time_preset_changed.connect(func(_idx: int): _update_lights())
	_update_lights()


func _update_lights() -> void:
	var night_or_dusk := GameState.time_preset_idx >= GameState.TimePreset.SUNSET
	var show_hl := _occupied or night_or_dusk
	for hl in _headlights:
		hl.visible = show_hl


func _physics_process(delta: float) -> void:
	if not GameState.is_playing or GameState.is_paused:
		return
	var throttle := Input.get_axis("move_back", "move_forward") if _occupied else 0.0
	var steer_in := Input.get_axis("move_left", "move_right") if _occupied else 0.0
	var braking := _occupied and Input.is_action_pressed("jump")
	if _occupied and Input.is_action_just_pressed("horn"):
		GameState.play_sfx("horn")

	var forward_dir := -global_transform.basis.z
	var signed_speed := linear_velocity.dot(forward_dir)
	_speed = signed_speed
	var steer_speed_factor := clampf(1.0 - absf(signed_speed) / (max_forward_speed * 1.25), 0.42, 1.0)
	_steer_angle = steer_in * max_steer_angle * steer_speed_factor
	var wheel_forward := forward_dir.rotated(Vector3.UP, -_steer_angle)
	var drive_count := 0
	for p in _wheel_local_points:
		if p.z > 0.0:
			drive_count += 1
	drive_count = maxi(drive_count, 1)
	var drive_allowed := not braking and absf(signed_speed) < (max_forward_speed if throttle >= 0.0 else max_reverse_speed)
	var opposing_throttle := throttle * signed_speed < -0.65

	for i in range(_wheel_rays.size()):
		var ray := _wheel_rays[i]
		ray.force_raycast_update()
		_wheel_loads[i] = 0.0
		if not ray.is_colliding():
			continue
		var hit_point := ray.get_collision_point()
		var normal := ray.get_collision_normal().normalized()
		var hit_distance := ray.global_position.distance_to(hit_point)
		var suspension_length := hit_distance - tire_radius
		var compression := clampf(suspension_rest - suspension_length, 0.0, suspension_travel + suspension_rest)
		if compression <= 0.0:
			continue
		var local_point := _wheel_local_points[i]
		var world_offset := global_transform.basis * local_point
		var point_velocity := linear_velocity + angular_velocity.cross(world_offset)
		var normal_speed := point_velocity.dot(normal)
		var raw_spring_load := maxf(0.0, spring_stiffness * compression - spring_damping * normal_speed)
		# Limit peak support force to three times static corner load. This prevents
		# a deep compression or landing from launching the lightweight vehicles.
		var gravity_value := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
		var static_corner_load := mass * gravity_value / float(maxi(_wheel_rays.size(), 1))
		var spring_load := minf(raw_spring_load, static_corner_load * 3.0)
		_wheel_loads[i] = spring_load
		apply_force(normal * spring_load, world_offset)

		# Tire side-force resists lateral slip; steering angles only the front axle.
		var is_front := local_point.z < 0.0
		var tire_forward := wheel_forward if is_front else forward_dir
		var tire_side := tire_forward.cross(normal).normalized()
		var lateral_speed := point_velocity.dot(tire_side)
		var lateral_force := -tire_side * lateral_speed * lateral_damping
		var lateral_limit := spring_load * tire_grip
		if lateral_force.length() > lateral_limit:
			lateral_force = lateral_force.normalized() * lateral_limit
		apply_force(lateral_force, world_offset)

		# Engine drives the rear axle. If throttle opposes travel, act as a brake first.
		var is_rear_drive := local_point.z > 0.0
		if braking or opposing_throttle:
			var longitudinal_speed := point_velocity.dot(forward_dir)
			var brake_force := -forward_dir * signf(longitudinal_speed) * minf(brake_force_max / float(_wheel_rays.size()), spring_load * tire_grip)
			apply_force(brake_force, world_offset)
		elif drive_allowed and is_rear_drive and absf(throttle) > 0.05:
			var per_wheel := engine_force_max * throttle / float(drive_count)
			per_wheel = clampf(per_wheel, -spring_load * tire_grip, spring_load * tire_grip)
			apply_force(forward_dir * per_wheel, world_offset)
		else:
			var rolling_speed := point_velocity.dot(forward_dir)
			apply_force(-forward_dir * rolling_speed * 34.0, world_offset)

	# Stabilize roll/pitch while retaining collision response. Add a modest,
	# speed-scaled steering yaw moment so front-axle steering remains perceptible
	# when the imported wheel pivots or tire contact points are imperfect.
	var steering_speed_factor := clampf(absf(signed_speed) / 4.0, 0.0, 1.0)
	var steering_yaw_torque := -steer_in * mass * 3.2 * steering_speed_factor
	apply_torque(Vector3(
		-angular_velocity.x * mass * 2.2,
		steering_yaw_torque,
		-angular_velocity.z * mass * 2.2
	))
	_speed = linear_velocity.dot(forward_dir)
	_wheel_spin -= (_speed * delta) / maxf(tire_radius, 0.1)
	if vehicle_type == "motorcycle":
		if _moto_steer:
			_apply_wheel_rotation(_moto_steer, -_steer_angle, 0.0)
		if _moto_wf:
			_apply_wheel_rotation(_moto_wf, 0.0, _wheel_spin)
		if _moto_wr:
			_apply_wheel_rotation(_moto_wr, 0.0, _wheel_spin)
	else:
		if _wheel_fl and _wheel_fl == _wheel_fl_spin:
			_apply_wheel_rotation(_wheel_fl, -_steer_angle, _wheel_spin)
		else:
			if _wheel_fl:
				_apply_wheel_rotation(_wheel_fl, -_steer_angle, 0.0)
			if _wheel_fl_spin:
				_apply_wheel_rotation(_wheel_fl_spin, 0.0, _wheel_spin)
		if _wheel_fr and _wheel_fr == _wheel_fr_spin:
			_apply_wheel_rotation(_wheel_fr, -_steer_angle, _wheel_spin)
		else:
			if _wheel_fr:
				_apply_wheel_rotation(_wheel_fr, -_steer_angle, 0.0)
			if _wheel_fr_spin:
				_apply_wheel_rotation(_wheel_fr_spin, 0.0, _wheel_spin)
		for sp in [_wheel_rl_spin, _wheel_rr_spin]:
			if sp:
				_apply_wheel_rotation(sp, 0.0, _wheel_spin)
	var brake_glow := 2.4 if (braking or opposing_throttle) else (0.7 if _occupied else 0.2)
	for bm in _brake_mats:
		bm.emission_energy_multiplier = brake_glow
	if _occupied and _engine_player:
		var speed_ratio := clampf(absf(_speed) / max_forward_speed, 0.0, 1.0)
		_engine_player.pitch_scale = lerpf(0.75, 1.95, speed_ratio)
		if not _engine_player.playing:
			_engine_player.play()
	elif _engine_player and _engine_player.playing:
		_engine_player.stop()
