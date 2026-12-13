extends Node3D
## Lightweight mobile-friendly ambient traffic using the project's existing low-poly GLB vehicle assets.
## Vehicles follow closed road loops; this is visual traffic and does not replace the player's drivable vehicles.

@export var traffic_count: int = 8
@export var traffic_speed_min: float = 5.5
@export var traffic_speed_max: float = 9.0

const VEHICLE_MODELS := [
	"res://assets/models/car_sedan.glb",
	"res://assets/models/motorcycle.glb",
	"res://assets/models/auto_rickshaw.glb"
]
const ROUTES: Array[Array] = [
	[Vector3(-56, 0.08, -3.0), Vector3(-3.0, 0.08, -3.0), Vector3(-3.0, 0.08, 56), Vector3(-56, 0.08, 56)],
	[Vector3(56, 0.08, 3.0), Vector3(3.0, 0.08, 3.0), Vector3(3.0, 0.08, -56), Vector3(56, 0.08, -56)],
	[Vector3(-56, 0.08, 53.0), Vector3(53.0, 0.08, 53.0), Vector3(53.0, 0.08, -56), Vector3(-56, 0.08, -56)],
	[Vector3(56, 0.08, -53.0), Vector3(-53.0, 0.08, -53.0), Vector3(-53.0, 0.08, 56), Vector3(56, 0.08, 56)]
]

var _traffic: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 42817
	_spawn_traffic()


func _spawn_traffic() -> void:
	for i in range(traffic_count):
		var route: Array = ROUTES[i % ROUTES.size()]
		var model_path: String = VEHICLE_MODELS[i % VEHICLE_MODELS.size()]
		var packed := load(model_path) as PackedScene
		if packed == null:
			push_warning("Traffic model missing: " + model_path)
			continue

		var vehicle := Node3D.new()
		vehicle.name = "AmbientTraffic_%02d" % i
		var model := packed.instantiate() as Node3D
		vehicle.add_child(model)
		if model_path.ends_with("car_sedan.glb"):
			model.rotation.y = PI / 2.0
		add_child(vehicle)

		var route_index := i % route.size()
		var start: Vector3 = route[route_index]
		var next: Vector3 = route[(route_index + 1) % route.size()]
		var offset := float(i / ROUTES.size()) * 0.22
		vehicle.position = start.lerp(next, offset)
		vehicle.look_at(next, Vector3.UP)

		var paint := _rng.randf_range(0.72, 1.0)
		model.scale = Vector3.ONE * (0.92 if i % 3 == 1 else 1.0)
		_traffic.append({
			"node": vehicle,
			"route": route,
			"segment": route_index,
			"speed": _rng.randf_range(traffic_speed_min, traffic_speed_max),
			"distance": start.distance_to(next) * offset,
			"tint": paint
		})


func _process(delta: float) -> void:
	# Freeze ambient traffic while the game is in menus or paused.
	if not GameState.is_playing or GameState.is_paused:
		return

	for item in _traffic:
		var vehicle: Node3D = item["node"]
		var route: Array = item["route"]
		var segment: int = item["segment"]
		var target: Vector3 = route[(segment + 1) % route.size()]
		var remaining := vehicle.position.distance_to(target)
		var step: float = float(item["speed"]) * delta
		if remaining <= max(step, 0.35):
			segment = (segment + 1) % route.size()
			item["segment"] = segment
			target = route[(segment + 1) % route.size()]
		var direction := target - vehicle.position
		direction.y = 0.0
		if direction.length_squared() > 0.001:
			vehicle.position += direction.normalized() * step
			vehicle.look_at(vehicle.position + direction.normalized(), Vector3.UP)
