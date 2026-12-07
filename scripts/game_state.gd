extends Node
## Global state, persistent save hydration via PillowfortStorage, and signals.

signal quality_changed(level: int)
signal weather_changed(is_raining: bool)
signal time_preset_changed(preset_idx: int)
signal contract_updated()
signal vehicle_changed(vehicle: Node)
signal credits_changed(new_credits: int)
signal sfx_requested(sfx_name: String)

enum Quality { LOW = 0, MEDIUM = 1, HIGH = 2, ULTRA = 3 }
enum TimePreset { DAYLIGHT = 0, GOLDEN_HOUR = 1, SUNSET = 2, NIGHT = 3 }

const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]
const TIME_NAMES := ["Daylight", "Golden Hour", "Sunset", "Night"]
const TIME_CLOCKS := ["11:30", "17:15", "18:30", "22:15"]

const SAVE_KEY := "nallur_save_v1"
const DEFAULT_SAVE := {
	"schemaVersion": 1,
	"credits": 500,
	"contractsCompleted": 0,
	"currentContractIdx": 0,
	"qualityLevel": 2,
	"timePresetIdx": 1,
	"isRaining": false,
	"autoCycleTime": false,
}

var credits: int = 500
var contracts_completed: int = 0
var current_contract_idx: int = 0
var quality_level: int = Quality.HIGH
var time_preset_idx: int = TimePreset.GOLDEN_HOUR
var is_raining: bool = false
var auto_cycle_time: bool = false
var muted: bool = false

var is_playing: bool = false
var is_paused: bool = false

var player: Node3D = null
var active_vehicle: Node3D = null
var nearby_vehicle: Node3D = null
var active_objective_pos: Vector3 = Vector3.ZERO
var active_objective_title: String = "Explore Nallur"
var vehicles: Array[Node3D] = []
var road_lines: Array[Dictionary] = []
var city_blocks: Array[Rect2] = []

var _unsub_auto_save: Callable


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_save()
	_start_auto_save()


func _exit_tree() -> void:
	if _unsub_auto_save.is_valid():
		_unsub_auto_save.call()


func _finite_float(val: Variant, fallback: float) -> float:
	if val is int or val is float:
		var f := float(val)
		if not is_nan(f) and not is_inf(f):
			return f
	return fallback


func _load_save() -> void:
	var res := await PillowfortStorage.get_value(SAVE_KEY, null)
	var data: Dictionary = DEFAULT_SAVE.duplicate(true)
	if res.get("ok", false) and res.get("data") is Dictionary:
		var raw: Dictionary = res["data"]
		data["credits"] = maxi(0, int(_finite_float(raw.get("credits"), 500.0)))
		data["contractsCompleted"] = maxi(0, int(_finite_float(raw.get("contractsCompleted"), 0.0)))
		data["currentContractIdx"] = maxi(0, int(_finite_float(raw.get("currentContractIdx"), 0.0)))
		data["qualityLevel"] = clampi(int(_finite_float(raw.get("qualityLevel"), 2.0)), 0, 3)
		data["timePresetIdx"] = clampi(int(_finite_float(raw.get("timePresetIdx"), 1.0)), 0, 3)
		data["isRaining"] = bool(raw.get("isRaining", false))
		data["autoCycleTime"] = bool(raw.get("autoCycleTime", false))

	credits = data["credits"]
	contracts_completed = data["contractsCompleted"]
	current_contract_idx = data["currentContractIdx"]
	quality_level = data["qualityLevel"]
	time_preset_idx = data["timePresetIdx"]
	is_raining = data["isRaining"]
	auto_cycle_time = data["autoCycleTime"]

	quality_changed.emit(quality_level)
	time_preset_changed.emit(time_preset_idx)
	weather_changed.emit(is_raining)
	credits_changed.emit(credits)
	contract_updated.emit()


func _build_save_payload() -> Dictionary:
	return {
		"schemaVersion": 1,
		"credits": credits,
		"contractsCompleted": contracts_completed,
		"currentContractIdx": current_contract_idx,
		"qualityLevel": quality_level,
		"timePresetIdx": time_preset_idx,
		"isRaining": is_raining,
		"autoCycleTime": auto_cycle_time,
	}


func save_now() -> void:
	PillowfortStorage.set_value(SAVE_KEY, _build_save_payload())


func _start_auto_save() -> void:
	_unsub_auto_save = PillowfortStorage.on_auto_save(func(_reason: String) -> Dictionary:
		return { SAVE_KEY: _build_save_payload() }
	, {"intervalMs": 10000})


func set_quality(level: int) -> void:
	quality_level = clampi(level, 0, 3)
	quality_changed.emit(quality_level)
	save_now()


func cycle_time_preset() -> void:
	time_preset_idx = (time_preset_idx + 1) % 4
	time_preset_changed.emit(time_preset_idx)
	save_now()


func set_time_preset(idx: int) -> void:
	time_preset_idx = clampi(idx, 0, 3)
	time_preset_changed.emit(time_preset_idx)
	save_now()


func toggle_rain() -> void:
	is_raining = not is_raining
	weather_changed.emit(is_raining)
	save_now()


func set_raining(val: bool) -> void:
	is_raining = val
	weather_changed.emit(is_raining)
	save_now()


func add_credits(amount: int) -> void:
	credits += amount
	credits_changed.emit(credits)
	save_now()


func set_active_vehicle(veh: Node3D) -> void:
	active_vehicle = veh
	vehicle_changed.emit(veh)


func get_district_name(pos: Vector3) -> String:
	if pos.x < 0.0 and pos.z < 0.0:
		return "Nallur Bazaar"
	elif pos.x >= 0.0 and pos.z < 0.0:
		return "Cyber Tech Plaza"
	elif pos.x < 0.0 and pos.z >= 0.0:
		return "Old Tea Quarter"
	else:
		return "Syndicate Dock"


func play_sfx(sfx_name: String) -> void:
	sfx_requested.emit(sfx_name)
