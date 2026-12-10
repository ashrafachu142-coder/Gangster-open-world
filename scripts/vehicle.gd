extends CharacterBody3D
## Drivable sedan, motorcycle and auto-rickshaw controller with stable steering and safe model fallbacks.

@export_enum("sedan", "motorcycle", "rickshaw") var vehicle_type: String = "sedan"
@export var display_name: String = "Nallur Sedan"
@export var body_tint: Color = Color(0.14, 0.36, 0.52)

var max_forward_speed := 24.0
var max_reverse_speed := 8.0
var engine_accel := 12.5
var brake_decel := 24.0
var coast_decel := 5.5
var steer_speed_rad := 2.1
var _speed := 0.0
var _steer_angle := 0.0
var _wheel_spin := 0.0
var _occupied := false
var _gravity := 18.0
var _model_root: Node3D
var _body_node: Node3D
var _wheel_fl: Node3D
var _wheel_fr: Node3D
var _wheel_fl_spin: Node3D
var _wheel_fr_spin: Node3D
var _wheel_rl_spin: Node3D
var _wheel_rr_spin: Node3D
var _moto_steer: Node3D
var _moto_wf: Node3D
var _moto_wr: Node3D
var _headlights: Array[SpotLight3D] = []
var _brake_mats: Array[StandardMaterial3D] = []
var _engine_player: AudioStreamPlayer3D


func _ready() -> void:
	if not GameState.vehicles.has(self):
		GameState.vehicles.append(self)
	_configure_stats()
	_spawn_model()
	_setup_lights_and_audio()


func _exit_tree() -> void:
	GameState.vehicles.erase(self)


func get_speed() -> float:
	return _speed


func get_speed_kmh() -> int:
	return int(round(absf(_speed) * 3.6))


func set_occupied(value: bool) -> void:
	_occupied = value
	if _engine_player:
		if value and _engine_player.stream != null and not _engine_player.playing:
			_engine_player.play()
		elif not value:
			_engine_player.stop()
	_update_lights()


func _configure_stats() -> void:
	var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null:
		collision = CollisionShape3D.new()
		collision.name = "CollisionShape3D"
		add_child(collision)
	var shape := BoxShape3D.new()
	match vehicle_type:
		"motorcycle":
			display_name = "Street Motorcycle"
			max_forward_speed = 27.0
			max_reverse_speed = 4.0
			engine_accel = 15.0
			brake_decel = 26.0
			steer_speed_rad = 2.5
			shape.size = Vector3(0.75, 1.15, 2.05)
			collision.position = Vector3(0, 0.58, 0)
		"rickshaw":
			display_name = "Nallur Auto-Rickshaw"
			max_forward_speed = 18.5
			max_reverse_speed = 6.0
			engine_accel = 10.5
			brake_decel = 22.0
			steer_speed_rad = 2.4
			shape.size = Vector3(1.32, 1.75, 2.40)
			collision.position = Vector3(0, 0.88, 0)
		_:
			display_name = "Indian Compact Sedan"
			max_forward_speed = 24.5
			max_reverse_speed = 8.0
			engine_accel = 12.0
			brake_decel = 25.0
			steer_speed_rad = 2.0
			shape.size = Vector3(1.82, 1.35, 4.20)
			collision.position = Vector3(0, 0.68, 0)
	collision.shape = shape


func _vehicle_model_path() -> String:
	match vehicle_type:
		"motorcycle":
			return "res://assets/models/motorcycle.glb"
		"rickshaw":
			return "res://assets/models/auto_rickshaw.glb"
		_:
			return "res://assets/models/car_sedan.glb"


func _spawn_model() -> void:
	var path := _vehicle_model_path()
	if ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			_model_root = packed.instantiate() as Node3D
	if _model_root == null:
		push_warning("Vehicle: using visible procedural fallback; model unavailable: " + path)
		_spawn_fallback_model()
		return

	add_child(_model_root)
	_body_node = _model_root.find_child("Body", true, false) as Node3D
	if _body_node == null:
		_body_node = _model_root.find_child("Frame", true, false) as Node3D
	if vehicle_type == "motorcycle":
		_moto_steer = _model_root.find_child("SteerPivot", true, false) as Node3D
		_moto_wf = _model_root.find_child("WheelFront", true, false) as Node3D
		_moto_wr = _model_root.find_child("WheelRear", true, false) as Node3D
	else:
		_wheel_fl = _model_root.find_child("WheelFL", true, false) as Node3D
		_wheel_fr = _model_root.find_child("WheelFR", true, false) as Node3D
		_wheel_fl_spin = _model_root.find_child("WheelFL_Spin", true, false) as Node3D
		_wheel_fr_spin = _model_root.find_child("WheelFR_Spin", true, false) as Node3D
		_wheel_rl_spin = _model_root.find_child("WheelRL_Spin", true, false) as Node3D
		_wheel_rr_spin = _model_root.find_child("WheelRR_Spin", true, false) as Node3D
	_apply_tint_and_collect_taillights(_model_root)


func _spawn_fallback_model() -> void:
	_model_root = Node3D.new()
	_model_root.name = "ProceduralVehicleFallback"
	add_child(_model_root)
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.65, 0.72, 3.4) if vehicle_type == "sedan" else Vector3(0.9, 0.7, 1.8)
	body.mesh = body_mesh
	body.position.y = 0.78
	var material := StandardMaterial3D.new()
	material.albedo_color = body_tint
	body.material_override = material
	_model_root.add_child(body)
	var wheel_positions := [
		Vector3(-0.82, 0.35, -1.15), Vector3(0.82, 0.35, -1.15),
		Vector3(-0.82, 0.35, 1.15), Vector3(0.82, 0.35, 1.15)
	]
	if vehicle_type == "motorcycle":
		wheel_positions = [Vector3(0, 0.32, -0.72), Vector3(0, 0.32, 0.72)]
	for point in wheel_positions:
		var wheel := MeshInstance3D.new()
		var wheel_mesh := CylinderMesh.new()
		wheel_mesh.top_radius = 0.31
		wheel_mesh.bottom_radius = 0.31
		wheel_mesh.height = 0.18
		wheel.mesh = wheel_mesh
		wheel.position = point
		wheel.rotation.z = PI * 0.5
		var wheel_material := StandardMaterial3D.new()
		wheel_material.albedo_color = Color(0.035, 0.04, 0.045)
		wheel.material_override = wheel_material
		_model_root.add_child(wheel)


func _apply_tint_and_collect_taillights(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh and mesh_instance.mesh.get_surface_count() > 0:
			var material := mesh_instance.mesh.surface_get_material(0)
			if material is StandardMaterial3D:
				if material.resource_name in ["CarPaint", "MotoPaint"]:
					var paint := (material as StandardMaterial3D).duplicate() as StandardMaterial3D
					paint.albedo_color = body_tint
					mesh_instance.material_override = paint
				elif "TailLight" in node.name or material.resource_name in ["Taillight", "MotoTL", "AutoTL"]:
					var tail := (material as StandardMaterial3D).duplicate() as StandardMaterial3D
					tail.emission_enabled = true
					tail.emission = Color(0.95, 0.08, 0.05)
					tail.emission_energy_multiplier = 0.4
					mesh_instance.material_override = tail
					_brake_mats.append(tail)
	for child in node.get_children():
		_apply_tint_and_collect_taillights(child)


func _setup_lights_and_audio() -> void:
	var offsets := [Vector3(-0.55, 0.65, -2.05), Vector3(0.55, 0.65, -2.05)]
	if vehicle_type == "motorcycle":
		offsets = [Vector3(0, 0.84, -0.70)]
	elif vehicle_type == "rickshaw":
		offsets = [Vector3(0, 0.66, -1.18)]
	for offset in offsets:
		var headlight := SpotLight3D.new()
		headlight.position = offset
		headlight.light_color = Color(1.0, 0.94, 0.80)
		headlight.light_energy = 2.6
		headlight.spot_range = 24.0
		headlight.spot_angle = 36.0
		headlight.shadow_enabled = false
		headlight.visible = false
		add_child(headlight)
		_headlights.append(headlight)

	_engine_player = AudioStreamPlayer3D.new()
	var engine_path := "res://assets/audio/engine_moto.wav" if vehicle_type == "motorcycle" else "res://assets/audio/engine_car.wav"
	if ResourceLoader.exists(engine_path):
		var engine_stream := load(engine_path)
		if engine_stream is AudioStreamWAV:
			(engine_stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		_engine_player.stream = engine_stream
	else:
		push_warning("Vehicle: engine audio missing: " + engine_path)
	_engine_player.volume_db = -8.0
	_engine_player.max_distance = 35.0
	add_child(_engine_player)
	GameState.time_preset_changed.connect(_on_time_preset_changed)
	_update_lights()


func _on_time_preset_changed(_index: int) -> void:
	_update_lights()


func _update_lights() -> void:
	var dusk_or_night := GameState.time_preset_idx >= GameState.TimePreset.SUNSET
	for headlight in _headlights:
		headlight.visible = _occupied or dusk_or_night


func _physics_process(delta: float) -> void:
	if not GameState.is_playing or GameState.is_paused:
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	var throttle := 0.0
	var steer_input := 0.0
	var braking := false
	if _occupied:
		throttle = Input.get_axis("move_back", "move_forward")
		steer_input = Input.get_axis("move_left", "move_right")
		braking = Input.is_action_pressed("jump")
		if Input.is_action_just_pressed("horn"):
			GameState.play_sfx("horn")
		if braking:
			_speed = move_toward(_speed, 0.0, brake_decel * delta)
		elif throttle > 0.05:
			if _speed < -0.5:
				_speed = move_toward(_speed, 0.0, brake_decel * delta)
			else:
				_speed = move_toward(_speed, max_forward_speed * throttle, engine_accel * delta)
		elif throttle < -0.05:
			if _speed > 0.5:
				_speed = move_toward(_speed, 0.0, brake_decel * delta)
				braking = true
			else:
				_speed = move_toward(_speed, max_reverse_speed * throttle, engine_accel * 0.75 * delta)
		else:
			_speed = move_toward(_speed, 0.0, coast_decel * delta)
	else:
		_speed = move_toward(_speed, 0.0, coast_decel * 2.0 * delta)

	if absf(_speed) > 0.25:
		var direction_sign := 1.0 if _speed >= 0.0 else -1.0
		var speed_factor := clampf(absf(_speed) / 7.5, 0.25, 1.0)
		rotation.y += steer_input * steer_speed_rad * speed_factor * direction_sign * delta
	_steer_angle = lerpf(_steer_angle, steer_input * 0.48, clampf(delta * 9.0, 0.0, 1.0))

	var forward := -global_transform.basis.z
	velocity.x = forward.x * _speed
	velocity.z = forward.z * _speed
	var speed_before_collision := Vector2(velocity.x, velocity.z).length()
	move_and_slide()
	if is_on_wall() and speed_before_collision > 0.5:
		_speed *= 0.45

	global_position.x = clampf(global_position.x, -106.0, 106.0)
	global_position.z = clampf(global_position.z, -106.0, 106.0)
	_animate_vehicle(delta, steer_input, throttle, braking)


func _animate_vehicle(delta: float, steer_input: float, throttle: float, braking: bool) -> void:
	var wheel_radius := 0.32 if vehicle_type != "rickshaw" else 0.24
	_wheel_spin -= (_speed * delta) / wheel_radius
	if vehicle_type == "motorcycle":
		if _moto_steer:
			_moto_steer.rotation.y = _steer_angle * 0.75
		if _moto_wf:
			_moto_wf.rotation.x = _wheel_spin
		if _moto_wr:
			_moto_wr.rotation.x = _wheel_spin
		if _body_node:
			var lean := -steer_input * clampf(absf(_speed) / 14.0, 0.0, 1.0) * 0.34
			_body_node.rotation.z = lerpf(_body_node.rotation.z, lean, delta * 8.0)
	else:
		if _wheel_fl:
			_wheel_fl.rotation.y = _steer_angle
		if _wheel_fr:
			_wheel_fr.rotation.y = _steer_angle
		for wheel in [_wheel_fl_spin, _wheel_fr_spin, _wheel_rl_spin, _wheel_rr_spin]:
			if wheel:
				wheel.rotation.x = _wheel_spin
		if _body_node:
			var roll := steer_input * clampf(absf(_speed) / 18.0, 0.0, 1.0) * 0.055
			var pitch := throttle * -0.025 if not braking else 0.04
			_body_node.rotation.z = lerpf(_body_node.rotation.z, roll, delta * 8.0)
			_body_node.rotation.x = lerpf(_body_node.rotation.x, pitch, delta * 8.0)

	var brake_glow := 2.4 if braking else (0.7 if _occupied else 0.2)
	for material in _brake_mats:
		material.emission_energy_multiplier = brake_glow
	if _occupied and _engine_player and _engine_player.stream != null:
		var speed_ratio := clampf(absf(_speed) / max_forward_speed, 0.0, 1.0)
		_engine_player.pitch_scale = lerpf(0.75, 1.95, speed_ratio)
