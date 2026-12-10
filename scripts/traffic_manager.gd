extends Node3D
## Lightweight ambient traffic. Vehicles follow closed road loops without physics bodies.

@export_range(0, 24, 1) var traffic_count: int = 8
@export_range(1.0, 20.0, 0.5) var traffic_speed_min: float = 5.5
@export_range(1.0, 20.0, 0.5) var traffic_speed_max: float = 9.0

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
	print("TrafficManager ready: ", _traffic.size(), "/", traffic_count, " ambient vehicles spawned.")


func _spawn_traffic() -> void:
	if traffic_speed_max < traffic_speed_min:
		traffic_speed_max = traffic_speed_min
	for index in range(traffic_count):
		var route: Array = ROUTES[index % ROUTES.size()]
		var model_path := String(VEHICLE_MODELS[index % VEHICLE_MODELS.size()])
		if not ResourceLoader.exists(model_path):
			push_warning("TrafficManager: missing model " + model_path)
			continue
		var packed := load(model_path) as PackedScene
		if packed == null:
			push_warning("TrafficManager: model import failed " + model_path)
			continue

		var vehicle := Node3D.new()
		vehicle.name = "AmbientTraffic_%02d" % index
		var model := packed.instantiate() as Node3D
		if model == null:
			push_warning("TrafficManager: model root is not Node3D: " + model_path)
			vehicle.queue_free()
			continue
		vehicle.add_child(model)
		add_child(vehicle)

		var segment := index % route.size()
		var start: Vector3 = route[segment]
		var next: Vector3 = route[(segment + 1) % route.size()]
		var spacing := float(index / ROUTES.size()) * 0.24
		vehicle.position = start.lerp(next, spacing)
		if vehicle.position.distance_squared_to(next) > 0.001:
			vehicle.look_at(next, Vector3.UP)
		model.scale = Vector3.ONE * (0.92 if index % 3 == 1 else 1.0)
		_traffic.append({
			"node": vehicle,
			"route": route,
			"segment": segment,
			"speed": _rng.randf_range(traffic_speed_min, traffic_speed_max)
		})


func _process(delta: float) -> void:
	if not GameState.is_playing or GameState.is_paused:
		return
	for item in _traffic:
		var vehicle: Node3D = item["node"]
		if not is_instance_valid(vehicle):
			continue
		var route: Array = item["route"]
		var segment := int(item["segment"])
		var distance_left := float(item["speed"]) * delta
		var safety := 0
		while distance_left > 0.0 and safety < route.size() + 1:
			var target: Vector3 = route[(segment + 1) % route.size()]
			var offset := target - vehicle.position
			offset.y = 0.0
			var remaining := offset.length()
			if remaining <= 0.001:
				segment = (segment + 1) % route.size()
				continue
			var direction := offset / remaining
			var travel := minf(distance_left, remaining)
			vehicle.position += direction * travel
			distance_left -= travel
			if remaining <= travel + 0.001:
				segment = (segment + 1) % route.size()
			if direction.length_squared() > 0.001:
				var desired := atan2(-direction.x, -direction.z)
				vehicle.rotation.y = lerp_angle(vehicle.rotation.y, desired, clampf(delta * 5.0, 0.0, 1.0))
			safety += 1
		item["segment"] = segment
