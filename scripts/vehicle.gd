extends CharacterBody3D
## Drivable Indian urban vehicles (Sedan, Motorcycle, Auto-Rickshaw) with acceleration, braking, reverse, steering, suspension tilt, wheel spin, lights, and horn.

@export_enum("sedan", "motorcycle", "rickshaw") var vehicle_type: String = "sedan"
@export var display_name: String = "Nallur Sedan"
@export var body_tint: Color = Color(0.14, 0.36, 0.52)

var max_forward_speed: float = 24.0
var max_reverse_speed: float = 8.0
var engine_accel: float = 12.5
var brake_decel: float = 24.0
var coast_decel: float = 5.5
var steer_speed_rad: float = 2.1

var _speed: float = 0.0
var _steer_angle: float = 0.0
var _wheel_spin: float = 0.0
var _occupied: bool = false
var _gravity: float = 18.0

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


func set_occupied(occ: bool) -> void:
	_occupied = occ
	if _engine_player:
		if occ:
			if _engine_player.stream != null and not _engine_player.playing:
				_engine_player.play()
		else:
			_engine_player.stop()
	_update_lights()


func _configure_stats() -> void:
	var col := $CollisionShape3D
	var box := BoxShape3D.new()
	match vehicle_type:
		"motorcycle":
			display_name = "Street Motorcycle"
			max_forward_speed = 27.0
			max_reverse_speed = 4.0
			engine_accel = 15.0
			brake_decel = 26.0
			steer_speed_rad = 2.5
			box.size = Vector3(0.75, 1.15, 2.05)
			col.position = Vector3(0, 0.58, 0)
		"rickshaw":
			display_name = "Nallur Auto-Rickshaw"
			max_forward_speed = 18.5
			max_reverse_speed = 6.0
			engine_accel = 10.5
			brake_decel = 22.0
			steer_speed_rad = 2.4
			box.size = Vector3(1.32, 1.75, 2.40)
			col.position = Vector3(0, 0.88, 0)
		_:
			display_name = "Indian Compact Sedan"
			max_forward_speed = 24.5
			max_reverse_speed = 8.0
			engine_accel = 12.0
			brake_decel = 25.0
			steer_speed_rad = 2.0
			box.size = Vector3(1.82, 1.35, 4.20)
			col.position = Vector3(0, 0.68, 0)
	col.shape = box


func _spawn_model() -> void:
	var path := "res://assets/models/car_sedan.glb"
	if vehicle_type == "motorcycle":
		path = "res://assets/models/motorcycle.glb"
	elif vehicle_type == "rickshaw":
		path = "res://assets/models/auto_rickshaw.glb"

	var scene: PackedScene = load(path)
	if scene:
		_model_root = scene.instantiate()
		add_child(_model_root)

		_body_node = _model_root.find_child("Body", true, false)
		if _body_node == null:
			_body_node = _model_root.find_child("Frame", true, false)

		if vehicle_type == "motorcycle":
			_moto_steer = _model_root.find_child("SteerPivot", true, false)
			_moto_wf = _model_root.find_child("WheelFront", true, false)
			_moto_wr = _model_root.find_child("WheelRear", true, false)
		else:
			_wheel_fl = _model_root.find_child("WheelFL", true, false)
			_wheel_fr = _model_root.find_child("WheelFR", true, false)
			_wheel_fl_spin = _model_root.find_child("WheelFL_Spin", true, false)
			_wheel_fr_spin = _model_root.find_child("WheelFR_Spin", true, false)
			_wheel_rl_spin = _model_root.find_child("WheelRL_Spin", true, false)
			_wheel_rr_spin = _model_root.find_child("WheelRR_Spin", true, false)

		_apply_tint_and_collect_taillights(_model_root)
	else:
		push_error("Vehicle model failed to load: " + path)


func _apply_tint_and_collect_taillights(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh and mi.mesh.get_surface_count() > 0:
			var mat := mi.mesh.surface_get_material(0)
			if mat is StandardMaterial3D:
				if mat.resource_name == "CarPaint" or mat.resource_name == "MotoPaint":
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
	# Dual forward SpotLight3D headlights (no shadow casting for WebGL2 60fps)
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

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	var throttle := 0.0
	var steer_in := 0.0
	var braking := false

	if _occupied:
		throttle = Input.get_axis("move_back", "move_forward")
		steer_in = Input.get_axis("move_right", "move_left")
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

	# Steering curve
	var target_steer := steer_in * 0.48
	_steer_angle = lerpf(_steer_angle, target_steer, clampf(delta * 9.0, 0.0, 1.0))

	if absf(_speed) > 0.25:
		var dir_sign := 1.0 if _speed >= 0.0 else -1.0
		var speed_factor := clampf(absf(_speed) / 7.5, 0.25, 1.0)
		rotation.y += steer_in * steer_speed_rad * speed_factor * dir_sign * delta

	var forward_dir := -global_transform.basis.z
	velocity.x = forward_dir.x * _speed
	velocity.z = forward_dir.z * _speed

	var pre_speed := Vector2(velocity.x, velocity.z).length()
	move_and_slide()
	var post_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_wall() and pre_speed > 0.5 and post_speed < pre_speed * 0.65:
		_speed *= 0.35

	# Clamp inside playable Nallur district
	global_position.x = clampf(global_position.x, -106.0, 106.0)
	global_position.z = clampf(global_position.z, -106.0, 106.0)

	# Animate wheels & suspension roll/pitch
	var wheel_rad := 0.32 if vehicle_type != "rickshaw" else 0.24
	_wheel_spin -= (_speed * delta) / wheel_rad

	if vehicle_type == "motorcycle":
		if _moto_steer:
			_moto_steer.rotation.y = _steer_angle * 0.75
		if _moto_wf:
			_moto_wf.rotation.x = _wheel_spin
		if _moto_wr:
			_moto_wr.rotation.x = _wheel_spin
		if _body_node:
			# Lean motorcycle smoothly into turns!
			var lean := -steer_in * clampf(absf(_speed) / 14.0, 0.0, 1.0) * 0.34
			_body_node.rotation.z = lerpf(_body_node.rotation.z, lean, delta * 8.0)
	else:
		if _wheel_fl: _wheel_fl.rotation.y = _steer_angle
		if _wheel_fr: _wheel_fr.rotation.y = _steer_angle
		for sp in [_wheel_fl_spin, _wheel_fr_spin, _wheel_rl_spin, _wheel_rr_spin]:
			if sp:
				sp.rotation.x = _wheel_spin
		if _body_node:
			var roll := steer_in * clampf(absf(_speed) / 18.0, 0.0, 1.0) * 0.055
			var pitch := (throttle * -0.025) if not braking else 0.04
			_body_node.rotation.z = lerpf(_body_node.rotation.z, roll, delta * 8.0)
			_body_node.rotation.x = lerpf(_body_node.rotation.x, pitch, delta * 8.0)

	# Update brake light emission
	var brake_glow := 2.4 if (braking or (_occupied and _speed < -0.3)) else (0.7 if _occupied else 0.2)
	for bm in _brake_mats:
		bm.emission_energy_multiplier = brake_glow

	# Engine sound pitch
	if _occupied and _engine_player and _engine_player.stream != null:
		var speed_ratio := clampf(absf(_speed) / max_forward_speed, 0.0, 1.0)
		_engine_player.pitch_scale = lerpf(0.75, 1.95, speed_ratio)
