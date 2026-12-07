extends Node
## Controls dynamic Day/Night cycle, AgX atmospheric lighting, wet-road PBR reflections, rain particles, and Quality tiers.

@export var world_env_path: NodePath
@export var sun_light_path: NodePath
@export var rain_particles_path: NodePath

var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _rain_particles: GPUParticles3D
var _sky_mat: ProceduralSkyMaterial
var _env: Environment

var _asphalt_mat: StandardMaterial3D
var _streetlights: Array[Dictionary] = [] # { "light": OmniLight3D, "bulb": MeshInstance3D }
var _sign_materials: Array[StandardMaterial3D] = []
var _store_lights: Array[OmniLight3D] = []

var _wetness: float = 0.0
var _target_wetness: float = 0.0
var _auto_clock: float = 17.25

# Preset definitions: sun_pitch_deg, sun_yaw_deg, sun_col, sun_energy, ambient_col, ambient_energy, sky_top, sky_horizon, ground_bottom, fog_col, fog_density, lights_on
const PRESETS := [
	{ # 0: Daylight
		"sun_pitch": -56.0, "sun_yaw": -35.0,
		"sun_col": Color(1.0, 0.96, 0.88), "sun_energy": 1.12,
		"amb_col": Color(0.68, 0.78, 0.92), "amb_energy": 0.42,
		"sky_top": Color(0.19, 0.44, 0.78), "sky_horizon": Color(0.66, 0.78, 0.88),
		"ground_bot": Color(0.24, 0.24, 0.25),
		"fog_col": Color(0.66, 0.75, 0.84), "fog_density": 0.0022,
		"lights": 0.0,
	},
	{ # 1: Golden Hour
		"sun_pitch": -20.0, "sun_yaw": -65.0,
		"sun_col": Color(1.0, 0.74, 0.42), "sun_energy": 1.02,
		"amb_col": Color(0.62, 0.52, 0.56), "amb_energy": 0.36,
		"sky_top": Color(0.22, 0.34, 0.58), "sky_horizon": Color(0.95, 0.62, 0.36),
		"ground_bot": Color(0.20, 0.16, 0.15),
		"fog_col": Color(0.84, 0.62, 0.46), "fog_density": 0.0032,
		"lights": 0.35,
	},
	{ # 2: Sunset
		"sun_pitch": -10.0, "sun_yaw": -80.0,
		"sun_col": Color(0.98, 0.48, 0.30), "sun_energy": 0.68,
		"amb_col": Color(0.46, 0.38, 0.52), "amb_energy": 0.40,
		"sky_top": Color(0.14, 0.17, 0.36), "sky_horizon": Color(0.90, 0.42, 0.32),
		"ground_bot": Color(0.14, 0.12, 0.16),
		"fog_col": Color(0.56, 0.38, 0.42), "fog_density": 0.0038,
		"lights": 0.85,
	},
	{ # 3: Night (balanced moody indigo-amber urban night, not monochrome blue)
		"sun_pitch": -48.0, "sun_yaw": 40.0,
		"sun_col": Color(0.58, 0.68, 0.88), "sun_energy": 0.30,
		"amb_col": Color(0.24, 0.28, 0.36), "amb_energy": 0.30,
		"sky_top": Color(0.04, 0.06, 0.12), "sky_horizon": Color(0.13, 0.16, 0.24),
		"ground_bot": Color(0.06, 0.06, 0.08),
		"fog_col": Color(0.11, 0.14, 0.20), "fog_density": 0.0042,
		"lights": 1.0,
	},
]


func setup_references(asphalt_mat: StandardMaterial3D, streetlights: Array[Dictionary], sign_mats: Array[StandardMaterial3D], store_lights: Array[OmniLight3D]) -> void:
	_asphalt_mat = asphalt_mat
	_streetlights = streetlights
	_sign_materials = sign_mats
	_store_lights = store_lights
	_apply_time_preset(GameState.time_preset_idx)
	_apply_quality(GameState.quality_level)
	_apply_weather(GameState.is_raining)


func _ready() -> void:
	_world_env = get_node_or_null(world_env_path)
	_sun = get_node_or_null(sun_light_path)
	_rain_particles = get_node_or_null(rain_particles_path)

	if _world_env and _world_env.environment:
		_env = _world_env.environment
		if _env.sky and _env.sky.sky_material is ProceduralSkyMaterial:
			_sky_mat = _env.sky.sky_material

	GameState.time_preset_changed.connect(_apply_time_preset)
	GameState.quality_changed.connect(_apply_quality)
	GameState.weather_changed.connect(_apply_weather)

	_apply_time_preset(GameState.time_preset_idx)
	_apply_quality(GameState.quality_level)
	_apply_weather(GameState.is_raining)


func _process(delta: float) -> void:
	# Smooth wet road transition
	if not is_equal_approx(_wetness, _target_wetness):
		_wetness = move_toward(_wetness, _target_wetness, delta * 0.45)
		_update_wetness_materials()

	# Keep rain box centered on active camera
	if _rain_particles and _rain_particles.emitting:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var cam_pos := cam.global_position
			_rain_particles.global_position = Vector3(cam_pos.x, cam_pos.y + 8.5, cam_pos.z)


func _apply_time_preset(idx: int) -> void:
	var p: Dictionary = PRESETS[clampi(idx, 0, PRESETS.size() - 1)]
	if _sun:
		_sun.rotation_degrees = Vector3(p["sun_pitch"], p["sun_yaw"], 0.0)
		_sun.light_color = p["sun_col"]
		_sun.light_energy = p["sun_energy"]

	if _env:
		_env.ambient_light_color = p["amb_col"]
		_env.ambient_light_energy = p["amb_energy"]
		_env.fog_light_color = p["fog_col"]
		var rain_fog_boost := 0.0028 if GameState.is_raining else 0.0
		_env.fog_density = float(p["fog_density"]) + rain_fog_boost

	if _sky_mat:
		_sky_mat.sky_top_color = p["sky_top"]
		_sky_mat.sky_horizon_color = p["sky_horizon"]
		_sky_mat.ground_bottom_color = p["ground_bot"]
		_sky_mat.ground_horizon_color = p["sky_horizon"] * 0.72

	var light_factor: float = p["lights"]
	var max_lights := _get_max_active_lights()
	var idx_l := 0
	for sl in _streetlights:
		var omni: OmniLight3D = sl.get("light")
		if is_instance_valid(omni):
			omni.visible = (light_factor > 0.05) and (idx_l < max_lights)
			omni.light_energy = 1.45 * light_factor
		idx_l += 1

	for st in _store_lights:
		if is_instance_valid(st):
			st.visible = light_factor > 0.15
			st.light_energy = 1.15 * light_factor

	for sm in _sign_materials:
		if sm:
			sm.emission_energy_multiplier = lerpf(0.35, 1.55, light_factor)


func _get_max_active_lights() -> int:
	match GameState.quality_level:
		GameState.Quality.LOW: return 4
		GameState.Quality.MEDIUM: return 10
		GameState.Quality.HIGH: return 16
		_: return 24


func _apply_weather(raining: bool) -> void:
	_target_wetness = 1.0 if raining else 0.0
	if _rain_particles:
		_rain_particles.emitting = raining
		match GameState.quality_level:
			GameState.Quality.LOW: _rain_particles.amount = 64
			GameState.Quality.MEDIUM: _rain_particles.amount = 140
			GameState.Quality.HIGH: _rain_particles.amount = 220
			GameState.Quality.ULTRA: _rain_particles.amount = 320
	_apply_time_preset(GameState.time_preset_idx)


func _update_wetness_materials() -> void:
	if _asphalt_mat:
		# Rain-slicked asphalt: low roughness for crisp sky/headlight/sign reflections, darker wet tone
		_asphalt_mat.roughness = lerpf(0.84, 0.14, _wetness)
		_asphalt_mat.metallic = lerpf(0.04, 0.28, _wetness)
		_asphalt_mat.albedo_color = Color(1.0, 1.0, 1.0).lerp(Color(0.62, 0.66, 0.72), _wetness)


func _apply_quality(level: int) -> void:
	var vp := get_viewport()
	if vp:
		match level:
			GameState.Quality.LOW:
				vp.scaling_3d_scale = 0.65
				vp.msaa_3d = Viewport.MSAA_DISABLED
			GameState.Quality.MEDIUM:
				vp.scaling_3d_scale = 0.85
				vp.msaa_3d = Viewport.MSAA_DISABLED
			GameState.Quality.HIGH:
				vp.scaling_3d_scale = 1.0
				vp.msaa_3d = Viewport.MSAA_2X
			GameState.Quality.ULTRA:
				vp.scaling_3d_scale = 1.0
				vp.msaa_3d = Viewport.MSAA_2X

	if _sun:
		match level:
			GameState.Quality.LOW:
				_sun.shadow_enabled = false
			GameState.Quality.MEDIUM:
				_sun.shadow_enabled = true
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				_sun.directional_shadow_max_distance = 75.0
			GameState.Quality.HIGH:
				_sun.shadow_enabled = true
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				_sun.directional_shadow_max_distance = 110.0
			GameState.Quality.ULTRA:
				_sun.shadow_enabled = true
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				_sun.directional_shadow_max_distance = 140.0

	if _env:
		_env.fog_enabled = (level >= GameState.Quality.MEDIUM)
		_env.glow_enabled = (level >= GameState.Quality.HIGH)

	_apply_time_preset(GameState.time_preset_idx)
	if _rain_particles:
		_apply_weather(GameState.is_raining)
