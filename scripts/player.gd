extends CharacterBody3D
## Third-person playable protagonist with smooth movement, jumping/vaulting, articulated animation, and vehicle interaction.

@export var walk_speed: float = 4.8
@export var sprint_speed: float = 8.6
@export var accel: float = 23.0
@export var decel: float = 29.0
@export_range(0.1, 1.0, 0.05) var air_control: float = 0.38
@export var jump_velocity: float = 6.4
@export var gravity: float = 18.0
@export var turn_speed: float = 12.0
# Godot humanoid retarget reference pose faces +Z; the controller moves forward along -Z.
@export var model_forward_offset: float = PI

@onready var visual_root: Node3D = $HeroModel
var _hip: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _forearm_l: Node3D
var _arm_r: Node3D
var _forearm_r: Node3D
var _leg_l: Node3D
var _shin_l: Node3D
var _leg_r: Node3D
var _shin_r: Node3D

var _walk_phase: float = 0.0
var _idle_phase: float = 0.0
var _last_step_half: int = -1
var _facing_yaw: float = 0.0
var _in_vehicle: bool = false
var _camera_rig: Node3D = null
var _mixamo_bridge: MixamoBridge = null
var _skeletal_player: AnimationPlayer = null
var _skeletal_clips: Dictionary = {}
var _last_skeletal_state: String = ""
var _biped_skeleton: Skeleton3D = null
var _biped_bones: Dictionary = {}
var _biped_base_rotations: Dictionary = {}
func _ready() -> void:
	GameState.player = self
	_strip_preview_only_nodes(visual_root)
	_cache_bones()
	_mixamo_bridge = get_node_or_null("MixamoBridge") as MixamoBridge
	_cache_skeletal_animations()
	_cache_biped_skeleton()


func _strip_preview_only_nodes(node: Node) -> void:
	# The source character preview includes its own camera, light and environment.
	# Remove those so the live game keeps its existing follow camera and world lighting.
	for child in node.get_children():
		if child is Camera3D and child.name == "PreviewCamera":
			(child as Camera3D).current = false
			child.queue_free()
		elif child is DirectionalLight3D or child is WorldEnvironment:
			child.queue_free()
		else:
			_strip_preview_only_nodes(child)


func _cache_bones() -> void:
	if not is_instance_valid(visual_root):
		return
	_hip = visual_root.find_child("Hip", true, false)
	_torso = visual_root.find_child("Torso", true, false)
	_head = visual_root.find_child("Head", true, false)
	_arm_l = visual_root.find_child("ArmL", true, false)
	_forearm_l = visual_root.find_child("ForearmL", true, false)
	_arm_r = visual_root.find_child("ArmR", true, false)
	_forearm_r = visual_root.find_child("ForearmR", true, false)
	_leg_l = visual_root.find_child("LegL", true, false)
	_shin_l = visual_root.find_child("ShinL", true, false)
	_leg_r = visual_root.find_child("LegR", true, false)
	_shin_r = visual_root.find_child("ShinR", true, false)


func _cache_skeletal_animations() -> void:
	# Imported GLB characters commonly expose their clips through an AnimationPlayer.
	# Prefer real skeleton animation when present; retain the legacy node animation as fallback.
	if not is_instance_valid(visual_root):
		return
	# Select the AnimationPlayer that actually contains the Male Adult 04
	# locomotion clips. Imported scenes can contain helper/empty players; choosing
	# the first one silently disables the real character animations.
	var preferred_player := visual_root.find_child("MixamoAnimationPlayer", true, false)
	if preferred_player is AnimationPlayer:
		_skeletal_player = preferred_player as AnimationPlayer
	else:
		var players: Array[Node] = []
		_collect_animation_players(visual_root, players)
		var best_score := -1
		for candidate in players:
			if not candidate is AnimationPlayer:
				continue
			var score := _score_humanoid_animation_player(candidate as AnimationPlayer)
			if score > best_score:
				best_score = score
				_skeletal_player = candidate as AnimationPlayer
	if _skeletal_player == null:
		return

	# The Male Adult 04 preview scene stores its animation tracks relative to
	# the "Root Scene" child. Re-resolve that target after instancing under
	# Player/HeroModel so animation tracks always address the live skeleton.
	var animation_root := visual_root.find_child("Root Scene", true, false)
	if animation_root is Node3D:
		_skeletal_player.root_node = _skeletal_player.get_path_to(animation_root)
		print("MALE04 ANIMATION ROOT | player=", _skeletal_player.get_path(),
			" | root_node=", _skeletal_player.root_node)
	else:
		push_warning("Player: Male Adult 04 animation root 'Root Scene' was not found; using imported AnimationPlayer root path.")

	for clip_name in _skeletal_player.get_animation_list():
		var key := String(clip_name).to_lower().replace("_", "").replace("-", "").replace(" ", "")
		if key.contains("idle") and not _skeletal_clips.has("idle"):
			_skeletal_clips["idle"] = clip_name
		elif key.contains("startwalk") and not _skeletal_clips.has("start_walk"):
			_skeletal_clips["start_walk"] = clip_name
		elif (key.contains("walk") or key.contains("walking")) and not _skeletal_clips.has("walk"):
			_skeletal_clips["walk"] = clip_name
		elif (key.contains("sprint") or key.contains("run") or key.contains("running")) and not _skeletal_clips.has("run"):
			_skeletal_clips["run"] = clip_name
		elif (key.contains("jump") or key.contains("leap")) and not _skeletal_clips.has("jump"):
			_skeletal_clips["jump"] = clip_name


func _score_humanoid_animation_player(candidate: AnimationPlayer) -> int:
	var found := {}
	for clip_name in candidate.get_animation_list():
		var key := String(clip_name).to_lower().replace("_", "").replace("-", "").replace(" ", "")
		if key.contains("idle"):
			found["idle"] = true
		if key.contains("walk"):
			found["walk"] = true
		if key.contains("run") or key.contains("sprint"):
			found["run"] = true
		if key.contains("jump") or key.contains("leap"):
			found["jump"] = true
	return found.size()


func _collect_animation_players(root: Node, output: Array[Node]) -> void:
	for child in root.get_children():
		if child is AnimationPlayer:
			output.append(child)
		_collect_animation_players(child, output)


func _play_skeletal_animation(horiz_speed: float, is_sprinting: bool) -> bool:
	# Fail closed: use only clips baked by Godot's humanoid Rest Fixer. Until the
	# native library exists, hold the model's clean rest pose rather than deforming
	# this custom rig with raw Mixamo rotations or the old crude procedural gait.
	if is_instance_valid(_mixamo_bridge):
		if _mixamo_bridge.is_ready():
			return _mixamo_bridge.update_movement(horiz_speed, is_sprinting, not is_on_floor())
		return true
	# Prefer the native-importer retargeted clips. Procedural animation remains the
	# safe fallback until the editor setup script has generated the library.
	if _skeletal_player == null or _skeletal_clips.is_empty():
		return false
	var state := "idle"
	if not is_on_floor() and _skeletal_clips.has("jump"):
		state = "jump"
	elif horiz_speed > 0.35:
		state = "run" if is_sprinting and _skeletal_clips.has("run") else "walk"
		# Play the downloaded start-walking transition once when moving out of idle.
		if state == "walk" and _skeletal_clips.has("start_walk"):
			if _last_skeletal_state in ["", "idle"] or (_last_skeletal_state == "start_walk" and _skeletal_player.is_playing()):
				state = "start_walk"
	if not _skeletal_clips.has(state):
		if state == "jump" and _skeletal_clips.has("idle"):
			state = "idle"
		elif state == "walk" and _skeletal_clips.has("run"):
			state = "run"
		else:
			return false
	# Jump is a one-shot clip. If it finishes before the physics body lands,
	# keep its final pose instead of restarting the jump every frame in mid-air.
	if state == "jump" and _last_skeletal_state == "jump" and not _skeletal_player.is_playing():
		return true
	var clip: StringName = _skeletal_clips[state]
	if _last_skeletal_state != state or not _skeletal_player.is_playing():
		_skeletal_player.play(clip, 0.18)
		_last_skeletal_state = state
	if state == "walk":
		_skeletal_player.speed_scale = clampf(horiz_speed / walk_speed, 0.75, 1.35)
	elif state == "run":
		_skeletal_player.speed_scale = clampf(horiz_speed / sprint_speed, 0.85, 1.3)
	else:
		_skeletal_player.speed_scale = 1.0
	return true


func set_camera_rig(rig: Node3D) -> void:
	_camera_rig = rig


func get_facing_yaw() -> float:
	return _facing_yaw


func enter_vehicle(veh: Node3D) -> void:
	_in_vehicle = true
	visible = false
	$CollisionShape3D.disabled = true
	GameState.set_active_vehicle(veh)
	GameState.play_sfx("vehicle_door")


func exit_vehicle(exit_pos: Vector3, exit_yaw: float) -> void:
	_in_vehicle = false
	global_position = exit_pos
	velocity = Vector3.ZERO
	_facing_yaw = exit_yaw
	if is_instance_valid(visual_root):
		visual_root.rotation.y = _facing_yaw + model_forward_offset
	visible = true
	$CollisionShape3D.disabled = false
	GameState.set_active_vehicle(null)
	GameState.play_sfx("vehicle_door")


func _physics_process(delta: float) -> void:
	if not GameState.is_playing or GameState.is_paused:
		return

	if _in_vehicle:
		if is_instance_valid(GameState.active_vehicle):
			global_position = GameState.active_vehicle.global_position
		return

	# Gravity
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		if Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity
			GameState.play_sfx("jump")

	# Camera-relative movement input
	var raw_x := Input.get_axis("move_left", "move_right")
	var raw_z := Input.get_axis("move_forward", "move_back")
	var input_vec := Vector2(raw_x, raw_z)
	if input_vec.length() > 1.0:
		input_vec = input_vec.normalized()

	var cam_yaw := 0.0
	if is_instance_valid(_camera_rig):
		cam_yaw = _camera_rig.get_yaw()
	elif get_viewport().get_camera_3d():
		cam_yaw = get_viewport().get_camera_3d().global_rotation.y

	var cam_basis := Basis(Vector3.UP, cam_yaw)
	var move_dir := (cam_basis * Vector3(input_vec.x, 0.0, input_vec.y))
	move_dir.y = 0.0
	if move_dir.length() > 0.001:
		move_dir = move_dir.normalized()

	var is_sprinting := Input.is_action_pressed("sprint") and input_vec.length() > 0.1
	var target_speed := sprint_speed if is_sprinting else walk_speed
	var target_vel := move_dir * target_speed * minf(input_vec.length(), 1.0)

	var input_strength := minf(input_vec.length(), 1.0)
	var on_ground := is_on_floor()
	var rate := accel if input_strength > 0.08 else decel
	if not on_ground:
		rate *= air_control
	# Preserve analogue stick magnitude; use stronger braking when the player releases input.
	velocity.x = move_toward(velocity.x, target_vel.x, rate * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, rate * delta)

	move_and_slide()

	# Smooth step-up over sidewalk curbs (0.16m) when moving into a low edge
	if is_on_floor() and is_on_wall() and move_dir.length() > 0.1:
		var test_pos := global_position + Vector3(0, 0.24, 0) + move_dir * 0.28
		if not test_move(Transform3D(Basis.IDENTITY, global_position + Vector3(0, 0.24, 0)), move_dir * 0.25):
			global_position.y += 0.22

	# Clamp inside playable city bounds (-108..+108)
	global_position.x = clampf(global_position.x, -108.0, 108.0)
	global_position.z = clampf(global_position.z, -108.0, 108.0)

	# Smooth facing rotation
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if move_dir.length() > 0.1 and horiz_speed > 0.3:
		var desired_yaw := atan2(-move_dir.x, -move_dir.z)
		var turn_blend := 1.0 - exp(-turn_speed * delta)
		_facing_yaw = lerp_angle(_facing_yaw, desired_yaw, turn_blend)
	if is_instance_valid(visual_root):
		visual_root.rotation.y = _facing_yaw + model_forward_offset

	if not _play_skeletal_animation(horiz_speed, is_sprinting):
		# Stop partial imported clips before procedural posing; otherwise they fight bone poses.
		if _skeletal_player != null and _skeletal_player.is_playing():
			_skeletal_player.stop()
		_last_skeletal_state = "procedural"
		if _biped_skeleton != null:
			_animate_biped(delta, horiz_speed, is_sprinting)
		else:
			_animate_character(delta, horiz_speed, is_sprinting)
	_update_nearby_vehicle()



func _cache_biped_skeleton() -> void:
	_biped_skeleton = _find_skeleton(visual_root)
	if _biped_skeleton == null:
		push_warning("Player: no Skeleton3D found on the active hero model.")
		return

	# Exact-name mapping first: substring matching previously risked assigning
	# Spine1/Spine2 to the wrong role and silently skipping limbs.
	var aliases := {
		"Bip01 Spine": ["spine_01.x", "bip01 spine", "spine"],
		"Bip01 Spine1": ["spine_02.x", "spine_03.x", "bip01 spine1", "spine1"],
		"Bip01 Head": ["head.x", "bip01 head", "head"],
		"Bip01 L UpperArm": ["arm_stretch.l", "bip01 l upperarm", "leftupperarm", "upperarm_l"],
		"Bip01 R UpperArm": ["arm_stretch.r", "bip01 r upperarm", "rightupperarm", "upperarm_r"],
		"Bip01 L Forearm": ["forearm_stretch.l", "bip01 l forearm", "leftforearm", "lowerarm_l"],
		"Bip01 R Forearm": ["forearm_stretch.r", "bip01 r forearm", "rightforearm", "lowerarm_r"],
		"Bip01 L Thigh": ["thigh_stretch.l", "bip01 l thigh", "leftthigh", "thigh_l"],
		"Bip01 R Thigh": ["thigh_stretch.r", "bip01 r thigh", "rightthigh", "thigh_r"],
		"Bip01 L Calf": ["leg_stretch.l", "bip01 l calf", "leftcalf", "calf_l"],
		"Bip01 R Calf": ["leg_stretch.r", "bip01 r calf", "rightcalf", "calf_r"]
	}
	var names_to_indices: Dictionary = {}
	for i in range(_biped_skeleton.get_bone_count()):
		names_to_indices[String(_biped_skeleton.get_bone_name(i)).to_lower().strip_edges()] = i
	for role in aliases:
		for alias in aliases[role]:
			if names_to_indices.has(alias):
				_biped_bones[role] = names_to_indices[alias]
				break
	print("Hero procedural bone map: ", _biped_bones)
	_biped_base_rotations.clear()
	for role in _biped_bones:
		var bone_index: int = int(_biped_bones[role])
		_biped_base_rotations[role] = _biped_skeleton.get_bone_pose_rotation(bone_index)

	if _biped_bones.size() < 8:
		push_warning("Player: incomplete humanoid bone map (%d roles); check imported skeleton names." % _biped_bones.size())



	# TEMP_HERO_SKELETON_DIAGNOSTIC
	var report_path := "user://hero_skeleton_report.txt"
	var report := FileAccess.open(report_path, FileAccess.WRITE)
	if report != null and _biped_skeleton != null:
		report.store_line("HERO SKELETON REST AND POSE REPORT")
		for role in _biped_bones:
			var idx: int = int(_biped_bones[role])
			var rest: Transform3D = _biped_skeleton.get_bone_rest(idx)
			var pose: Quaternion = _biped_skeleton.get_bone_pose_rotation(idx)
			report.store_line("%s | bone=%s | parent=%d | rest=%s | pose=%s" % [role, _biped_skeleton.get_bone_name(idx), _biped_skeleton.get_bone_parent(idx), str(rest.basis.get_rotation_quaternion()), str(pose)])
		report.close()
		print("Skeleton diagnostic saved: ", report_path)
	else:
		print("Could not create skeleton diagnostic report.")

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _set_biped_rotation(bone_name: String, angle: float) -> void:
	if _biped_skeleton == null:
		return
	var bone_index := int(_biped_bones.get(bone_name, -1))
	if bone_index >= 0:
		_biped_skeleton.set_bone_pose_rotation(bone_index, Quaternion(Vector3.RIGHT, angle))


func _animate_biped(delta: float, horiz_speed: float, is_sprinting: bool) -> void:
	if _biped_skeleton == null:
		return

	# Restore imported pose before applying procedural movement.
	for role in _biped_bones:
		var bone_index: int = int(_biped_bones[role])
		var base_rotation: Quaternion = _biped_base_rotations.get(role, Quaternion.IDENTITY)
		_biped_skeleton.set_bone_pose_rotation(bone_index, base_rotation)

	if not is_on_floor():
		_set_biped_pose_offset("Bip01 L UpperArm", -0.10)
		_set_biped_pose_offset("Bip01 R UpperArm", -0.10)
		_set_biped_pose_offset("Bip01 L Thigh", 0.10)
		_set_biped_pose_offset("Bip01 R Thigh", -0.08)
		return

	if horiz_speed > 0.35:
		_walk_phase += delta * (9.0 if is_sprinting else 6.5)
		var swing := sin(_walk_phase) * (0.22 if is_sprinting else 0.15)
		_set_biped_pose_offset("Bip01 L Thigh", swing)
		_set_biped_pose_offset("Bip01 R Thigh", -swing)
		_set_biped_pose_offset("Bip01 L UpperArm", -swing * 0.65)
		_set_biped_pose_offset("Bip01 R UpperArm", swing * 0.65)
		_set_biped_pose_offset("Bip01 L Forearm", 0.08)
		_set_biped_pose_offset("Bip01 R Forearm", 0.08)
	else:
		_idle_phase += delta * 1.8
		var breath := sin(_idle_phase) * 0.012
		_set_biped_pose_offset("Bip01 Spine", breath)
		_set_biped_pose_offset("Bip01 Spine1", breath * 0.5)
		_set_biped_pose_offset("Bip01 L UpperArm", -0.025)
		_set_biped_pose_offset("Bip01 R UpperArm", -0.025)

func _set_biped_pose_offset(role: String, angle: float) -> void:
	if _biped_skeleton == null:
		return
	var bone_index: int = int(_biped_bones.get(role, -1))
	if bone_index >= 0:
		var base_rotation: Quaternion = _biped_base_rotations.get(role, Quaternion.IDENTITY)
		var offset := Quaternion(Vector3.RIGHT, angle)
		_biped_skeleton.set_bone_pose_rotation(bone_index, base_rotation * offset)

func _animate_character(delta: float, horiz_speed: float, is_sprinting: bool) -> void:
	if _hip == null:
		return

	_idle_phase += delta * 2.1

	if not is_on_floor():
		# Athletic leap/vault pose
		_hip.position.y = lerpf(_hip.position.y, 0.94, delta * 10.0)
		if _torso:
			_torso.rotation.x = lerpf(_torso.rotation.x, -0.18, delta * 10.0)
		if _leg_l: _leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.65, delta * 10.0)
		if _shin_l: _shin_l.rotation.x = lerpf(_shin_l.rotation.x, -0.85, delta * 10.0)
		if _leg_r: _leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.45, delta * 10.0)
		if _shin_r: _shin_r.rotation.x = lerpf(_shin_r.rotation.x, -0.35, delta * 10.0)
		if _arm_l: _arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.85, delta * 10.0)
		if _arm_r: _arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.55, delta * 10.0)
		return

	var move_blend := clampf(horiz_speed / walk_speed, 0.0, 1.8)
	if move_blend > 0.08:
		var freq := 8.5 if not is_sprinting else 12.2
		_walk_phase += delta * freq * clampf(move_blend, 0.6, 1.25)

		# Footstep audio trigger on zero crossings
		var step_half := int(floor(_walk_phase / PI))
		if step_half != _last_step_half:
			_last_step_half = step_half
			GameState.play_sfx("footstep")

		var stride_amp := clampf(move_blend * 0.52, 0.0, 0.82)
		var s := sin(_walk_phase)
		var c := cos(_walk_phase)

		# Hip vertical bob + lateral shift
		_hip.position.y = 0.92 + absf(c) * 0.045 * clampf(move_blend, 0.0, 1.2)
		_hip.rotation.z = s * 0.04 * clampf(move_blend, 0.0, 1.0)

		# Torso forward lean & counter-twist
		if _torso:
			_torso.rotation.x = lerpf(_torso.rotation.x, -0.14 if is_sprinting else -0.05, delta * 10.0)
			_torso.rotation.y = -s * 0.11 * clampf(move_blend, 0.0, 1.0)
		if _head:
			_head.rotation.y = s * 0.06 * clampf(move_blend, 0.0, 1.0)

		# Legs (+X rotation moves foot toward -Z forward; -X bends knee back)
		if _leg_l: _leg_l.rotation.x = s * stride_amp
		if _leg_r: _leg_r.rotation.x = -s * stride_amp
		if _shin_l: _shin_l.rotation.x = -maxf(0.0, -c * 0.85 + 0.15) * clampf(move_blend, 0.0, 1.1)
		if _shin_r: _shin_r.rotation.x = -maxf(0.0, c * 0.85 + 0.15) * clampf(move_blend, 0.0, 1.1)

		# Arms swing opposite to legs
		var arm_amp := stride_amp * 0.85
		if _arm_l: _arm_l.rotation.x = -s * arm_amp
		if _arm_r: _arm_r.rotation.x = s * arm_amp
		if _forearm_l: _forearm_l.rotation.x = 0.35 + maxf(0.0, -s) * 0.45
		if _forearm_r: _forearm_r.rotation.x = 0.35 + maxf(0.0, s) * 0.45
	else:
		# Natural idle breathing
		var breath := sin(_idle_phase)
		_hip.position.y = lerpf(_hip.position.y, 0.92 + breath * 0.008, delta * 8.0)
		_hip.rotation.z = lerpf(_hip.rotation.z, 0.0, delta * 8.0)
		if _torso:
			_torso.rotation.x = lerpf(_torso.rotation.x, breath * 0.02, delta * 8.0)
			_torso.rotation.y = lerpf(_torso.rotation.y, 0.0, delta * 8.0)
		if _head:
			_head.rotation.y = lerpf(_head.rotation.y, sin(_idle_phase * 0.45) * 0.08, delta * 6.0)
		for leg in [_leg_l, _leg_r, _shin_l, _shin_r, _arm_l, _arm_r]:
			if leg:
				leg.rotation.x = lerpf(leg.rotation.x, 0.0, delta * 10.0)
		if _forearm_l: _forearm_l.rotation.x = lerpf(_forearm_l.rotation.x, 0.12, delta * 8.0)
		if _forearm_r: _forearm_r.rotation.x = lerpf(_forearm_r.rotation.x, 0.12, delta * 8.0)


func _update_nearby_vehicle() -> void:
	var best: Node3D = null
	var best_dist := 3.6
	for v in GameState.vehicles:
		if not is_instance_valid(v):
			continue
		var d := global_position.distance_to(v.global_position)
		if d < best_dist:
			best_dist = d
			best = v
	GameState.nearby_vehicle = best
