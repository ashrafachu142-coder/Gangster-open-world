extends Control
## Real-time Minimap showing Nallur roads, city blocks, vehicles, objective beacon, and player heading.

@export var map_radius_world: float = 95.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var sz := size
	var center := sz * 0.5
	var radius_px := minf(sz.x, sz.y) * 0.5 - 4.0
	if radius_px <= 8.0:
		return

	# Background circle / rounded radar pad
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.07, 0.10, 0.88), true)
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.18, 0.78, 0.88, 0.65), false, 2.0)

	var p_pos := Vector3.ZERO
	var p_yaw := 0.0
	if is_instance_valid(GameState.active_vehicle):
		p_pos = GameState.active_vehicle.global_position
		p_yaw = GameState.active_vehicle.global_rotation.y
	elif is_instance_valid(GameState.player):
		p_pos = GameState.player.global_position
		p_yaw = GameState.player.get_facing_yaw()

	var px_per_m := radius_px / map_radius_world

	# Draw road grid lines relative to player (north-up clean navigation)
	var road_col := Color(0.24, 0.27, 0.32, 0.95)
	var block_col := Color(0.11, 0.14, 0.18, 0.95)
	var clip_rect := Rect2(Vector2(3, 3), sz - Vector2(6, 6))

	# City blocks
	for blk in GameState.city_blocks:
		var top_left := center + Vector2(blk.position.x - p_pos.x, blk.position.y - p_pos.z) * px_per_m
		var r_sz := blk.size * px_per_m
		var r := Rect2(top_left, r_sz).intersection(clip_rect)
		if r.size.x > 0.5 and r.size.y > 0.5:
			draw_rect(r, block_col, true)
			draw_rect(r, Color(0.20, 0.25, 0.30, 0.5), false, 1.0)

	# Road axes
	for road in GameState.road_lines:
		var a: Vector2 = road["a"]
		var b: Vector2 = road["b"]
		var w_px: float = maxf(3.0, float(road.get("w", 12.0)) * px_per_m)
		var pa := center + Vector2(a.x - p_pos.x, a.y - p_pos.z) * px_per_m
		var pb := center + Vector2(b.x - p_pos.x, b.y - p_pos.z) * px_per_m
		pa = pa.clamp(clip_rect.position, clip_rect.end)
		pb = pb.clamp(clip_rect.position, clip_rect.end)
		if pa.distance_to(pb) > 1.0:
			draw_line(pa, pb, road_col, w_px)

	# Vehicles
	for v in GameState.vehicles:
		if not is_instance_valid(v):
			continue
		var rel := Vector2(v.global_position.x - p_pos.x, v.global_position.z - p_pos.z) * px_per_m
		if rel.length() <= radius_px - 4.0:
			var vcol := Color(0.95, 0.78, 0.22) if v != GameState.active_vehicle else Color(0.2, 0.95, 1.0)
			draw_circle(center + rel, 3.2, vcol)

	# Active objective beacon
	var obj_rel := Vector2(GameState.active_objective_pos.x - p_pos.x, GameState.active_objective_pos.z - p_pos.z) * px_per_m
	var clamped_obj := obj_rel
	var out_of_range := obj_rel.length() > radius_px - 7.0
	if out_of_range:
		clamped_obj = obj_rel.normalized() * (radius_px - 7.0)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
	draw_circle(center + clamped_obj, 5.5 + pulse * 2.0, Color(1.0, 0.65, 0.12, 0.35))
	draw_circle(center + clamped_obj, 4.0, Color(1.0, 0.75, 0.18, 1.0))

	# Player heading arrow at center (Godot -Z is North / Up on map, yaw=0 faces -Z)
	var fwd := Vector2(-sin(p_yaw), -cos(p_yaw))
	var right := Vector2(fwd.y, -fwd.x)
	var tip := center + fwd * 8.0
	var left_pt := center - fwd * 5.0 - right * 5.0
	var right_pt := center - fwd * 5.0 + right * 5.0
	draw_colored_polygon(PackedVector2Array([tip, left_pt, center - fwd * 2.5, right_pt]), Color(0.15, 0.95, 1.0))

	# Compass N badge
	draw_string(ThemeDB.fallback_font, Vector2(center.x - 4.0, 14.0), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(0.8, 0.95, 1.0, 0.85))
