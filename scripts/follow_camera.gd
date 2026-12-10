extends Node3D
## Smooth collision-aware third-person camera rig supporting mouse look, mobile drag look, vehicle framing, and title orbit.

@export var mouse_sensitivity: float = 0.0032
@export var min_pitch_deg: float = -48.0
@export var max_pitch_deg: float = 24.0
@export var foot_distance: float = 2.35
@export var drive_distance: float = 6.2
@export var foot_height: float = 1.52
@export var drive_height: float = 2.05

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var _yaw: float = 0.0
var _pitch: float = -0.12
var _orbit_angle: float = 0.4
var _dragging: bool = false
var _look_touch_index: int = -1


func _ready() -> void:
	if spring_arm:
		spring_arm.spring_length = foot_distance
		spring_arm.collision_mask = 1


func get_yaw() -> float:
	return _yaw


func apply_look_delta(dx: float, dy: float) -> void:
	_yaw -= dx * mouse_sensitivity
	_pitch = clampf(_pitch - dy * mouse_sensitivity, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))


func _unhandled_input(event: InputEvent) -> void:
	if not GameState.is_playing or GameState.is_paused:
		return

	# On Android, reserve the left side for the movement joystick and use
	# right-side finger drags for camera look. UI buttons consume their own touches.
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var view_width := get_viewport().get_visible_rect().size.x
		if touch.pressed and _look_touch_index == -1 and touch.position.x >= view_width * 0.42:
			_look_touch_index = touch.index
		elif not touch.pressed and touch.index == _look_touch_index:
			_look_touch_index = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _look_touch_index:
			apply_look_delta(drag.relative.x, drag.relative.y)
			return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			# Allow smooth drag-look or pointer capture when clicking canvas
			_dragging = true
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_dragging = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			foot_distance = clampf(foot_distance - 0.4, 2.5, 6.5)
			drive_distance = clampf(drive_distance - 0.5, 4.2, 9.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			foot_distance = clampf(foot_distance + 0.4, 2.5, 6.5)
			drive_distance = clampf(drive_distance + 0.5, 4.2, 9.5)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _dragging:
			apply_look_delta(mm.relative.x, mm.relative.y)


func _process(delta: float) -> void:
	if not GameState.is_playing:
		# Cinematic sweeping orbit inside the open Central Nallur Junction for Title Screen
		_orbit_angle += delta * 0.14
		var center := Vector3(0.0, 2.4, 0.0)
		var rad := 12.5
		var cam_pos := Vector3(cos(_orbit_angle) * rad, 6.4 + sin(_orbit_angle * 0.7) * 1.1, sin(_orbit_angle) * rad)
		global_position = cam_pos
		if spring_arm:
			spring_arm.spring_length = 0.0
			spring_arm.rotation = Vector3.ZERO
		rotation = Vector3.ZERO
		look_at(center, Vector3.UP)
		return

	var driving := is_instance_valid(GameState.active_vehicle)
	var target_node: Node3D = GameState.active_vehicle if driving else GameState.player
	if not is_instance_valid(target_node):
		return

	var target_h := drive_height if driving else foot_height
	var desired_pos := target_node.global_position + Vector3(0.0, target_h, 0.0)
	global_position = global_position.lerp(desired_pos, clampf(delta * 14.0, 0.0, 1.0))

	# Gently auto-align behind vehicle when driving & steering
	if driving and absf(GameState.active_vehicle.get_speed()) > 2.5 and not _dragging:
		var veh_yaw := GameState.active_vehicle.global_rotation.y
		_yaw = lerp_angle(_yaw, veh_yaw, clampf(delta * 1.6, 0.0, 1.0))

	rotation = Vector3(0.0, _yaw, 0.0)
	if spring_arm:
		spring_arm.rotation = Vector3(_pitch, 0.0, 0.0)
		var target_len := drive_distance if driving else foot_distance
		spring_arm.spring_length = lerpf(spring_arm.spring_length, target_len, clampf(delta * 8.0, 0.0, 1.0))

	if camera:
		var spd := 0.0
		if driving:
			spd = absf(GameState.active_vehicle.get_speed())
		var target_fov := 66.0 + clampf(spd * 0.45, 0.0, 10.0)
		camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 5.0, 0.0, 1.0))
