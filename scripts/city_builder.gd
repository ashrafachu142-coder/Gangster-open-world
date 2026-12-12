extends Node3D
## Builds the Nallur urban road grid, sidewalks, multi-storey Indian buildings, signage, tea stalls, streetlights, trees, and NPCs.

signal city_built(asphalt_mat: StandardMaterial3D, streetlights: Array, sign_mats: Array, store_lights: Array)

const ROAD_CENTERS := [-56.0, 0.0, 56.0]
const ROAD_WIDTH := 12.0
const ROAD_HALF := 6.0
const BLOCK_CENTERS := [-28.0, 28.0]
const OUTER_BLOCK_CENTERS := [-84.0, -28.0, 28.0, 84.0]
const BLOCK_SIZE := 44.0
const BLOCK_HALF := 22.0
const SIDEWALK_HEIGHT := 0.16

var _asphalt_mat: StandardMaterial3D
var _sidewalk_mat: StandardMaterial3D
var _curb_mat: StandardMaterial3D
var _shutter_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _concrete_mat: StandardMaterial3D
var _metal_dark_mat: StandardMaterial3D
var _brick_mat: StandardMaterial3D
var _stucco_mats: Array[StandardMaterial3D] = []
var _awning_mats: Array[StandardMaterial3D] = []
var _sign_mats: Array[StandardMaterial3D] = []
var _sign_meshes: Array[ArrayMesh] = []
var _streetlights: Array[Dictionary] = []
var _store_lights: Array[OmniLight3D] = []
var _road_mark_white: StandardMaterial3D
var _road_mark_yellow: StandardMaterial3D

var _palm_scene: PackedScene
var _banyan_scene: PackedScene
var _lamp_scene: PackedScene
var _tea_scene: PackedScene
var _npc_scene: PackedScene
var _indian_bazaar_scene: PackedScene


func build_city(world_root: Node3D) -> void:
	_init_materials()
	_preload_models()
	_build_ground_and_roads(world_root)
	_build_blocks_and_architecture(world_root)
	_build_outer_skyline(world_root)
	_spawn_streetlights_and_props(world_root)
	_spawn_npcs(world_root)
	city_built.emit(_asphalt_mat, _streetlights, _sign_mats, _store_lights)


func _preload_models() -> void:
	_palm_scene = load("res://assets/models/palm_tree.glb")
	_banyan_scene = load("res://assets/models/banyan_tree.glb")
	_lamp_scene = load("res://assets/models/streetlight.glb")
	_tea_scene = load("res://assets/models/tea_stall.glb")
	_npc_scene = load("res://scenes/npc.tscn")
	var bazaar_path := "res://assets/models/indian_bazaar/market_district.glb"
	if ResourceLoader.exists(bazaar_path):
		_indian_bazaar_scene = load(bazaar_path) as PackedScene


func _load_optional_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _init_materials() -> void:
	# Asphalt PBR with a visible fallback when source textures are absent.
	_asphalt_mat = StandardMaterial3D.new()
	var asphalt_albedo_path := "res://assets/textures/asphalt_albedo.jpg"
	_asphalt_mat.albedo_texture = _load_optional_texture(asphalt_albedo_path)
	_asphalt_mat.albedo_color = Color.WHITE if _asphalt_mat.albedo_texture != null else Color(0.12, 0.13, 0.14)
	var asphalt_normal_path := "res://assets/textures/asphalt_normal.jpg"
	if ResourceLoader.exists(asphalt_normal_path):
		_asphalt_mat.normal_texture = load(asphalt_normal_path)
		_asphalt_mat.normal_enabled = _asphalt_mat.normal_texture != null
	else:
		_asphalt_mat.normal_enabled = false
	var asphalt_roughness_path := "res://assets/textures/asphalt_roughness.jpg"
	if ResourceLoader.exists(asphalt_roughness_path):
		_asphalt_mat.roughness_texture = load(asphalt_roughness_path)
	_asphalt_mat.roughness = 0.84
	_asphalt_mat.metallic = 0.02
	_asphalt_mat.uv1_triplanar = true
	_asphalt_mat.uv1_scale = Vector3(0.16, 0.16, 0.16)
	# Sidewalk PBR
	_sidewalk_mat = StandardMaterial3D.new()
	_sidewalk_mat.albedo_texture = _load_optional_texture("res://assets/textures/sidewalk_albedo.jpg")
	_sidewalk_mat.albedo_color = Color.WHITE if _sidewalk_mat.albedo_texture != null else Color(0.48, 0.47, 0.43)
	_sidewalk_mat.normal_texture = _load_optional_texture("res://assets/textures/sidewalk_normal.jpg")
	_sidewalk_mat.normal_enabled = _sidewalk_mat.normal_texture != null
	_sidewalk_mat.normal_scale = 0.75
	_sidewalk_mat.roughness_texture = _load_optional_texture("res://assets/textures/sidewalk_roughness.jpg")
	_sidewalk_mat.roughness = 0.88
	_sidewalk_mat.uv1_triplanar = true
	_sidewalk_mat.uv1_scale = Vector3(0.30, 0.30, 0.30)

	_curb_mat = StandardMaterial3D.new()
	_curb_mat.albedo_color = Color(0.56, 0.55, 0.52)
	_curb_mat.roughness = 0.90

	# Corrugated Shutters PBR
	_shutter_mat = StandardMaterial3D.new()
	_shutter_mat.albedo_texture = load("res://assets/textures/shutter_albedo.png")
	_shutter_mat.normal_enabled = true
	_shutter_mat.normal_texture = load("res://assets/textures/shutter_normal.png")
	_shutter_mat.roughness_texture = load("res://assets/textures/shutter_roughness.png")
	_shutter_mat.metallic = 0.45
	_shutter_mat.roughness = 0.65
	_shutter_mat.uv1_triplanar = true
	_shutter_mat.uv1_scale = Vector3(0.32, 0.32, 0.32)

	# Brick Wall PBR
	_brick_mat = StandardMaterial3D.new()
	_brick_mat.albedo_texture = _load_optional_texture("res://assets/textures/brick_wall_albedo.jpg")
	_brick_mat.albedo_color = Color.WHITE if _brick_mat.albedo_texture != null else Color(0.48, 0.27, 0.19)
	_brick_mat.normal_texture = _load_optional_texture("res://assets/textures/brick_wall_normal.jpg")
	_brick_mat.normal_enabled = _brick_mat.normal_texture != null
	_brick_mat.roughness_texture = _load_optional_texture("res://assets/textures/brick_wall_roughness.jpg")
	_brick_mat.roughness = 0.88
	_brick_mat.uv1_triplanar = true
	_brick_mat.uv1_scale = Vector3(0.24, 0.24, 0.24)

	# Varied Stucco Indian facade tones
	var stucco_albedo := _load_optional_texture("res://assets/textures/stucco_wall_albedo.jpg")
	var stucco_norm := _load_optional_texture("res://assets/textures/stucco_wall_normal.jpg")
	var stucco_rough := _load_optional_texture("res://assets/textures/stucco_wall_roughness.jpg")
	var tints := [
		Color(0.95, 0.84, 0.65), # Warm Ochre Cream
		Color(0.88, 0.68, 0.52), # Dusty Terracotta
		Color(0.76, 0.82, 0.75), # Monsoon Sage
		Color(0.84, 0.83, 0.80), # Concrete Sandstone
		Color(0.32, 0.36, 0.42), # Modern Dark Slate
	]
	for t in tints:
		var m := StandardMaterial3D.new()
		m.albedo_texture = stucco_albedo
		m.albedo_color = t
		m.normal_texture = stucco_norm
		m.normal_enabled = stucco_norm != null
		m.normal_scale = 0.65
		m.roughness_texture = stucco_rough
		m.roughness = 0.86
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.20, 0.20, 0.20)
		_stucco_mats.append(m)

	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.05, 0.08, 0.11)
	_glass_mat.metallic = 0.35
	_glass_mat.roughness = 0.08

	_concrete_mat = StandardMaterial3D.new()
	_concrete_mat.albedo_color = Color(0.54, 0.53, 0.50)
	_concrete_mat.roughness = 0.88

	_metal_dark_mat = StandardMaterial3D.new()
	_metal_dark_mat.albedo_color = Color(0.14, 0.16, 0.18)
	_metal_dark_mat.metallic = 0.72
	_metal_dark_mat.roughness = 0.42

	for ac in [Color(0.68, 0.18, 0.14), Color(0.14, 0.42, 0.46), Color(0.78, 0.52, 0.14), Color(0.16, 0.26, 0.48)]:
		var am := StandardMaterial3D.new()
		am.albedo_color = ac
		am.roughness = 0.74
		_awning_mats.append(am)

	_road_mark_white = StandardMaterial3D.new()
	_road_mark_white.albedo_color = Color(0.86, 0.86, 0.84)
	_road_mark_white.roughness = 0.85

	_road_mark_yellow = StandardMaterial3D.new()
	_road_mark_yellow.albedo_color = Color(0.88, 0.68, 0.14)
	_road_mark_yellow.roughness = 0.82

	# 8 Signboard UV-quads from signs_atlas.png (2 cols x 4 rows)
	var sign_tex := _load_optional_texture("res://assets/textures/signs_atlas.png")
	var sign_emit := _load_optional_texture("res://assets/textures/signs_emissive.png")
	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_color = Color(0.82, 0.68, 0.42) if sign_tex == null else Color.WHITE
	sign_mat.albedo_texture = sign_tex
	sign_mat.roughness = 0.42
	sign_mat.emission_enabled = sign_emit != null
	if sign_emit != null:
		sign_mat.emission_texture = sign_emit
		sign_mat.emission_energy_multiplier = 0.85
	_sign_mats.append(sign_mat)

	for idx in 8:
		_sign_meshes.append(_create_sign_quad_mesh(idx, sign_mat))


func _create_sign_quad_mesh(idx: int, mat: StandardMaterial3D) -> ArrayMesh:
	var col := idx % 2
	var row := int(idx / 2)
	var u0 := col * 0.5 + 0.01
	var u1 := (col + 1) * 0.5 - 0.01
	var v0 := row * 0.25 + 0.01
	var v1 := (row + 1) * 0.25 - 0.01

	var hw := 1.95
	var hh := 0.56
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	st.set_normal(Vector3(0, 0, 1))
	st.set_uv(Vector2(u0, v0)); st.add_vertex(Vector3(-hw, hh, 0))
	st.set_uv(Vector2(u1, v0)); st.add_vertex(Vector3(hw, hh, 0))
	st.set_uv(Vector2(u1, v1)); st.add_vertex(Vector3(hw, -hh, 0))
	st.set_uv(Vector2(u0, v0)); st.add_vertex(Vector3(-hw, hh, 0))
	st.set_uv(Vector2(u1, v1)); st.add_vertex(Vector3(hw, -hh, 0))
	st.set_uv(Vector2(u0, v1)); st.add_vertex(Vector3(-hw, -hh, 0))
	return st.commit()


func _build_ground_and_roads(root: Node3D) -> void:
	# Continuous ground asphalt slab with static collider
	var ground_body := StaticBody3D.new()
	ground_body.name = "AsphaltGround"
	root.add_child(ground_body)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(320.0, 0.5, 320.0)
	col.shape = box
	col.position = Vector3(0.0, -0.25, 0.0)
	ground_body.add_child(col)

	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(320.0, 320.0)
	plane.material = _asphalt_mat
	mi.mesh = plane
	ground_body.add_child(mi)

	# Register road axes for Minimap
	GameState.road_lines.clear()
	for rx in ROAD_CENTERS:
		GameState.road_lines.append({"a": Vector2(rx, -110.0), "b": Vector2(rx, 110.0), "w": ROAD_WIDTH})
	for rz in ROAD_CENTERS:
		GameState.road_lines.append({"a": Vector2(-110.0, rz), "b": Vector2(110.0, rz), "w": ROAD_WIDTH})

	# Road markings (dashed center lines + yellow curb lines + zebra crosswalks)
	var markings_root := Node3D.new()
	markings_root.name = "RoadMarkings"
	root.add_child(markings_root)

	# Dashed center lines between intersections
	for rx in ROAD_CENTERS:
		for seg_pair in [[-102.0, -64.0], [-48.0, -8.0], [8.0, 48.0], [64.0, 102.0]]:
			var z := float(seg_pair[0]) + 2.0
			while z < float(seg_pair[1]) - 1.5:
				_add_marking_strip(markings_root, Vector3(rx, 0.015, z), Vector2(0.18, 2.6), _road_mark_white)
				_add_marking_strip(markings_root, Vector3(rx - 5.2, 0.014, z), Vector2(0.14, 4.2), _road_mark_yellow)
				_add_marking_strip(markings_root, Vector3(rx + 5.2, 0.014, z), Vector2(0.14, 4.2), _road_mark_yellow)
				z += 5.5

	for rz in ROAD_CENTERS:
		for seg_pair in [[-102.0, -64.0], [-48.0, -8.0], [8.0, 48.0], [64.0, 102.0]]:
			var x := float(seg_pair[0]) + 2.0
			while x < float(seg_pair[1]) - 1.5:
				_add_marking_strip(markings_root, Vector3(x, 0.015, rz), Vector2(2.6, 0.18), _road_mark_white)
				_add_marking_strip(markings_root, Vector3(x, 0.014, rz - 5.2), Vector2(4.2, 0.14), _road_mark_yellow)
				_add_marking_strip(markings_root, Vector3(x, 0.014, rz + 5.2), Vector2(4.2, 0.14), _road_mark_yellow)
				x += 5.5

	# Zebra crosswalks at the 9 intersections
	for rx in ROAD_CENTERS:
		for rz in ROAD_CENTERS:
			for s_i in range(-4, 5):
				var off := float(s_i) * 1.15
				_add_marking_strip(markings_root, Vector3(rx + off, 0.016, rz - 6.6), Vector2(0.52, 2.2), _road_mark_white)
				_add_marking_strip(markings_root, Vector3(rx + off, 0.016, rz + 6.6), Vector2(0.52, 2.2), _road_mark_white)
				_add_marking_strip(markings_root, Vector3(rx - 6.6, 0.016, rz + off), Vector2(2.2, 0.52), _road_mark_white)
				_add_marking_strip(markings_root, Vector3(rx + 6.6, 0.016, rz + off), Vector2(2.2, 0.52), _road_mark_white)


func _add_marking_strip(parent: Node3D, pos: Vector3, sz: Vector2, mat: StandardMaterial3D) -> void:
	var mi := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(sz.x, 0.01, sz.y)
	q.material = mat
	mi.mesh = q
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _build_blocks_and_architecture(root: Node3D) -> void:
	GameState.city_blocks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204

	var blocks_node := Node3D.new()
	blocks_node.name = "CityBlocks"
	root.add_child(blocks_node)

	var sign_counter := 0

	for bx in OUTER_BLOCK_CENTERS:
		for bz in OUTER_BLOCK_CENTERS:
			var is_inner := absf(bx) < 40.0 and absf(bz) < 40.0
			var blk_center := Vector3(bx, 0.0, bz)
			GameState.city_blocks.append(Rect2(bx - BLOCK_HALF, bz - BLOCK_HALF, BLOCK_SIZE, BLOCK_SIZE))
			# Reserve one full inner block for the imported, real-scale South Asian bazaar.
			# The original generated buildings and sidewalk are skipped only when the GLB exists.
			if is_inner and bx == -28.0 and bz == 28.0 and _indian_bazaar_scene != null:
				_spawn_indian_bazaar_district(blocks_node, blk_center)
				continue
			_create_sidewalk_slab(blocks_node, blk_center)

			var corner_offsets := [
				{"off": Vector3(-10.2, 0.0, -10.2), "w": 13.6, "d": 13.6, "yaw": 0.0},
				{"off": Vector3(10.2, 0.0, -10.2),  "w": 13.6, "d": 13.6, "yaw": -PI * 0.5},
				{"off": Vector3(-10.2, 0.0, 10.2),  "w": 13.6, "d": 13.6, "yaw": PI * 0.5},
				{"off": Vector3(10.2, 0.0, 10.2),   "w": 13.6, "d": 13.6, "yaw": PI},
			]

			for c_idx in corner_offsets.size():
				var info: Dictionary = corner_offsets[c_idx]
				var pos: Vector3 = blk_center + info["off"] + Vector3(0.0, SIDEWALK_HEIGHT, 0.0)
				if is_inner and ((bx < 0 and bz > 0 and c_idx == 1) or (bx > 0 and bz < 0 and c_idx == 2)):
					_spawn_plaza_park(blocks_node, pos, rng)
					continue

				var floors := rng.randi_range(2, 4) if is_inner else rng.randi_range(2, 5)
				var w: float = info["w"] - rng.randf_range(0.0, 1.4)
				var d: float = info["d"] - rng.randf_range(0.0, 1.4)
				_create_indian_building(blocks_node, pos, w, d, floors, info["yaw"], sign_counter, is_inner, rng)
				sign_counter += 1


func _spawn_indian_bazaar_district(parent: Node3D, center: Vector3) -> void:
	if _indian_bazaar_scene == null:
		return
	var district := _indian_bazaar_scene.instantiate() as Node3D
	if district == null:
		push_warning("Indian bazaar GLB did not instantiate as Node3D; retaining generated city blocks.")
		return
	district.name = "ImportedIndianBazaarDistrict"
	district.position = center
	parent.add_child(district)

	# The source pack intentionally ships without physics. Build static mesh collision
	# from its imported geometry so the player cannot walk through shops and stalls.
	var collision_body := StaticBody3D.new()
	collision_body.name = "IndianBazaarStaticCollision"
	parent.add_child(collision_body)
	_add_bazaar_mesh_collisions(district, collision_body)


func _add_bazaar_mesh_collisions(node: Node, collision_body: StaticBody3D) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and child.mesh != null:
			var shape: Shape3D = child.mesh.create_trimesh_shape()
			if shape != null:
				var collision := CollisionShape3D.new()
				collision.shape = shape
				collision.transform = collision_body.global_transform.affine_inverse() * child.global_transform
				collision_body.add_child(collision)
		_add_bazaar_mesh_collisions(child, collision_body)


func _create_sidewalk_slab(parent: Node3D, center: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.position = center + Vector3(0.0, SIDEWALK_HEIGHT * 0.5, 0.0)
	parent.add_child(sb)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(BLOCK_SIZE, SIDEWALK_HEIGHT, BLOCK_SIZE)
	col.shape = shape
	sb.add_child(col)

	var top_mesh := MeshInstance3D.new()
	var top_box := BoxMesh.new()
	top_box.size = Vector3(BLOCK_SIZE - 0.18, SIDEWALK_HEIGHT, BLOCK_SIZE - 0.18)
	top_box.material = _sidewalk_mat
	top_mesh.mesh = top_box
	sb.add_child(top_mesh)

	var curb_mesh := MeshInstance3D.new()
	var curb_box := BoxMesh.new()
	curb_box.size = Vector3(BLOCK_SIZE, SIDEWALK_HEIGHT * 0.85, BLOCK_SIZE)
	curb_box.material = _curb_mat
	curb_mesh.mesh = curb_box
	curb_mesh.position = Vector3(0.0, -0.01, 0.0)
	sb.add_child(curb_mesh)


func _create_indian_building(parent: Node3D, base_pos: Vector3, w: float, d: float, floors: int, yaw: float, sign_idx: int, detailed_lights: bool, rng: RandomNumberGenerator) -> void:
	var b_root := StaticBody3D.new()
	b_root.position = base_pos
	b_root.rotation.y = yaw
	parent.add_child(b_root)

	var ground_h := 3.6
	var floor_h := 3.05
	var total_h := ground_h + (floors - 1) * floor_h

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, total_h, d)
	col.shape = shape
	col.position = Vector3(0.0, total_h * 0.5, 0.0)
	b_root.add_child(col)

	var use_brick := (sign_idx % 4 == 1)
	var upper_mat: Material = _brick_mat if use_brick else _stucco_mats[sign_idx % _stucco_mats.size()]
	var lower_mat: Material = _stucco_mats[(sign_idx + 2) % _stucco_mats.size()]

	_add_box_mesh(b_root, Vector3(w, ground_h, d), Vector3(0.0, ground_h * 0.5, 0.0), lower_mat)

	var upper_h := total_h - ground_h
	var uw := w - (0.35 if sign_idx % 2 == 0 else 0.0)
	var ud := d - (0.35 if sign_idx % 2 == 0 else 0.0)
	_add_box_mesh(b_root, Vector3(uw, upper_h, ud), Vector3(0.0, ground_h + upper_h * 0.5, 0.0), upper_mat)

	var parapet_h := 0.72
	_add_box_mesh(b_root, Vector3(uw + 0.16, 0.22, ud + 0.16), Vector3(0.0, total_h + 0.11, 0.0), _concrete_mat)
	_add_box_mesh(b_root, Vector3(uw, parapet_h, 0.25), Vector3(0.0, total_h + parapet_h * 0.5, ud * 0.5 - 0.12), upper_mat)
	_add_box_mesh(b_root, Vector3(uw, parapet_h, 0.25), Vector3(0.0, total_h + parapet_h * 0.5, -ud * 0.5 + 0.12), upper_mat)
	_add_box_mesh(b_root, Vector3(0.25, parapet_h, ud), Vector3(-uw * 0.5 + 0.12, total_h + parapet_h * 0.5, 0.0), upper_mat)
	_add_box_mesh(b_root, Vector3(0.25, parapet_h, ud), Vector3(uw * 0.5 - 0.12, total_h + parapet_h * 0.5, 0.0), upper_mat)

	_add_box_mesh(b_root, Vector3(2.8, 2.1, 2.8), Vector3(rng.randf_range(-2.2, 2.2), total_h + 1.05, rng.randf_range(-2.2, 2.2)), lower_mat)
	var tank := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.68
	cyl.bottom_radius = 0.68
	cyl.height = 1.45
	cyl.material = _metal_dark_mat
	tank.mesh = cyl
	tank.position = Vector3(-uw * 0.25, total_h + 0.75, -ud * 0.25)
	b_root.add_child(tank)

	var awning_mat := _awning_mats[sign_idx % _awning_mats.size()]
	var faces := [
		{"rot_y": PI, "span": w, "depth": d, "u_span": uw, "u_depth": ud, "street": true},
		{"rot_y": -PI * 0.5, "span": d, "depth": w, "u_span": ud, "u_depth": uw, "street": true},
		{"rot_y": 0.0, "span": w, "depth": d, "u_span": uw, "u_depth": ud, "street": false},
		{"rot_y": PI * 0.5, "span": d, "depth": w, "u_span": ud, "u_depth": uw, "street": false},
	]
	for f_i in faces.size():
		var f: Dictionary = faces[f_i]
		var span: float = f["span"]
		var half_depth: float = f["depth"] * 0.5
		var u_span: float = f["u_span"]
		var u_half_depth: float = f["u_depth"] * 0.5
		var face_node := Node3D.new()
		face_node.rotation.y = f["rot_y"]
		b_root.add_child(face_node)

		if f["street"]:
			# Street-facing architecture pass: recessed shop portals, concrete pilasters,
			# and weathering ledges break up the flat procedural facade silhouette.
			var pilaster_mat: Material = _concrete_mat
			for px in [-span * 0.5 + 0.34, span * 0.5 - 0.34]:
				_add_box_mesh(face_node, Vector3(0.34, ground_h + 0.12, 0.34), Vector3(px, (ground_h + 0.12) * 0.5, half_depth + 0.10), pilaster_mat)
				_add_box_mesh(face_node, Vector3(0.48, 0.16, 0.52), Vector3(px, ground_h + 0.16, half_depth + 0.10), _concrete_mat)
			_add_box_mesh(face_node, Vector3(span - 0.55, 0.12, 0.34), Vector3(0.0, 0.18, half_depth + 0.12), _concrete_mat)
			var bay_count := 2
			var bay_step := (span - 2.4) / float(bay_count)
			for b_i in bay_count:
				var bx := -span * 0.5 + 1.2 + bay_step * (b_i + 0.5)
				var use_shutter := ((sign_idx + b_i + f_i) % 3 == 0)
				_add_box_mesh(face_node, Vector3(3.1, 2.45, 0.14), Vector3(bx, 1.32, half_depth + 0.03), _shutter_mat if use_shutter else _glass_mat)
				_add_box_mesh(face_node, Vector3(3.3, 0.14, 0.20), Vector3(bx, 2.58, half_depth + 0.04), _concrete_mat)

			# Slim steel awning posts and fascia give shopfronts a readable real-world scale.
			for post_x in [-span * 0.5 + 1.05, span * 0.5 - 1.05]:
				_add_box_mesh(face_node, Vector3(0.075, 1.12, 0.075), Vector3(post_x, 2.28, half_depth + 1.22), _metal_dark_mat)
			var awn := MeshInstance3D.new()
			var abox := BoxMesh.new()
			abox.size = Vector3(span - 1.4, 0.10, 1.45)
			abox.material = awning_mat
			awn.mesh = abox
			awn.position = Vector3(0.0, 2.86, half_depth + 0.65)
			awn.rotation.x = 0.24
			face_node.add_child(awn)

			var q_idx := (sign_idx + f_i) % _sign_meshes.size()
			_add_box_mesh(face_node, Vector3(4.05, 1.22, 0.16), Vector3(0.0, 3.52, half_depth + 0.10), _metal_dark_mat)
			var sign_face := MeshInstance3D.new()
			sign_face.mesh = _sign_meshes[q_idx]
			sign_face.position = Vector3(0.0, 3.52, half_depth + 0.19)
			face_node.add_child(sign_face)

			if detailed_lights and f_i == 0 and (sign_idx % 2 == 0):
				var st_light := OmniLight3D.new()
				st_light.position = Vector3(0.0, 2.65, half_depth + 1.1)
				st_light.light_color = Color(1.0, 0.78, 0.48)
				st_light.light_energy = 1.0
				st_light.omni_range = 8.5
				st_light.omni_attenuation = 1.6
				st_light.shadow_enabled = false
				face_node.add_child(st_light)
				_store_lights.append(st_light)

		# Upper-floor windows, concrete chajja sunshades, and balconies on ALL 4 faces
		for fl in range(1, floors):
			var fy := ground_h + (fl - 1) * floor_h + 1.45
			var win_count := 3
			var win_span := u_span - 2.2
			var step := win_span / float(win_count)
			for wi in win_count:
				var wx := -win_span * 0.5 + step * (wi + 0.5)
				var fz := u_half_depth + 0.02
				_add_box_mesh(face_node, Vector3(1.45, 1.35, 0.10), Vector3(wx, fy, fz), _glass_mat)
				_add_box_mesh(face_node, Vector3(1.75, 0.11, 0.48), Vector3(wx, fy + 0.74, fz + 0.20), _concrete_mat)
				_add_box_mesh(face_node, Vector3(1.60, 0.10, 0.22), Vector3(wx, fy - 0.70, fz + 0.08), _concrete_mat)

			if f["street"] and (fl + sign_idx) % 2 == 1:
				var bz := u_half_depth + 0.52
				_add_box_mesh(face_node, Vector3(4.2, 0.16, 1.05), Vector3(0.0, fy - 0.92, bz), _concrete_mat)
				_add_box_mesh(face_node, Vector3(4.2, 0.12, 0.08), Vector3(0.0, fy - 0.45, bz + 0.48), _metal_dark_mat)
				# Five evenly spaced balcony balusters instead of a single solid slab-like rail.
				for rail_i in range(5):
					var rail_x := -1.85 + float(rail_i) * 0.925
					_add_box_mesh(face_node, Vector3(0.055, 0.48, 0.07), Vector3(rail_x, fy - 0.72, bz + 0.48), _metal_dark_mat)


func _add_box_mesh(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	b.material = mat
	mi.mesh = b
	mi.position = pos
	parent.add_child(mi)
	return mi


func _spawn_plaza_park(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	# Shaded urban mini-park with banyan/palm trees & planter curb
	_add_box_mesh(parent, Vector3(9.5, 0.28, 9.5), pos + Vector3(0.0, 0.14, 0.0), _curb_mat)
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.16, 0.30, 0.14)
	grass_mat.roughness = 0.92
	_add_box_mesh(parent, Vector3(8.8, 0.32, 8.8), pos + Vector3(0.0, 0.16, 0.0), grass_mat)

	if _banyan_scene:
		var tree := _banyan_scene.instantiate()
		tree.position = pos + Vector3(0.0, 0.30, 0.0)
		tree.rotation.y = rng.randf() * TAU
		parent.add_child(tree)
		_add_trunk_collider(parent, tree.position, 0.42)

	for off in [Vector3(-3.2, 0.30, -3.2), Vector3(3.2, 0.30, 3.2)]:
		if _palm_scene:
			var palm := _palm_scene.instantiate()
			palm.position = pos + off
			palm.rotation.y = rng.randf() * TAU
			parent.add_child(palm)
			_add_trunk_collider(parent, palm.position, 0.30)


func _add_trunk_collider(parent: Node3D, pos: Vector3, rad: float) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos + Vector3(0.0, 1.5, 0.0)
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = rad
	cyl.height = 3.0
	col.shape = cyl
	sb.add_child(col)
	parent.add_child(sb)


func _build_outer_skyline(root: Node3D) -> void:
	# Mobile draw-call optimization: batch distant skyline silhouettes by material.
	# Keep these far buildings non-colliding; they are visual background only.
	var sky_node := Node3D.new()
	sky_node.name = "DistantSkyline"
	root.add_child(sky_node)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091

	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE

	# One MultiMesh for the continuous perimeter band.
	var perimeter_mm := MultiMesh.new()
	perimeter_mm.transform_format = MultiMesh.TRANSFORM_3D
	perimeter_mm.mesh = unit_box
	perimeter_mm.instance_count = 28
	for i in range(28):
		var angle := (float(i) / 28.0) * TAU
		var dist := 145.0
		var w := rng.randf_range(10.0, 18.0)
		var h := rng.randf_range(8.0, 16.0)
		var transform := Transform3D(Basis(Vector3.UP, -angle).scaled(Vector3(w, h, 12.0)), Vector3(cos(angle) * dist, h * 0.5, sin(angle) * dist))
		perimeter_mm.set_instance_transform(i, transform)
	var perimeter_batch := MultiMeshInstance3D.new()
	perimeter_batch.name = "PerimeterSilhouetteBatch"
	perimeter_batch.multimesh = perimeter_mm
	perimeter_batch.material_override = _stucco_mats[3]
	perimeter_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky_node.add_child(perimeter_batch)

	# Bucket varied skyline towers into five material batches, preserving seeded
	# positions/heights while reducing dozens of MeshInstance nodes to five.
	var transforms_by_material: Array[Array] = []
	for material_index in range(_stucco_mats.size()):
		transforms_by_material.append([])
	for i in range(44):
		var angle := (float(i) / 44.0) * TAU
		var dist := rng.randf_range(128.0, 165.0)
		var px := cos(angle) * dist
		var pz := sin(angle) * dist
		var h := rng.randf_range(14.0, 42.0)
		var w := rng.randf_range(12.0, 22.0)
		var material_index := i % _stucco_mats.size()
		transforms_by_material[material_index].append(
			Transform3D(Basis().scaled(Vector3(w, h, w)), Vector3(px, h * 0.5, pz))
		)
	for material_index in range(transforms_by_material.size()):
		var transforms: Array = transforms_by_material[material_index]
		if transforms.is_empty():
			continue
		var tower_mm := MultiMesh.new()
		tower_mm.transform_format = MultiMesh.TRANSFORM_3D
		tower_mm.mesh = unit_box
		tower_mm.instance_count = transforms.size()
		for instance_index in range(transforms.size()):
			tower_mm.set_instance_transform(instance_index, transforms[instance_index])
		var tower_batch := MultiMeshInstance3D.new()
		tower_batch.name = "SkylineBatch_Material_%d" % material_index
		tower_batch.multimesh = tower_mm
		tower_batch.material_override = _stucco_mats[material_index]
		tower_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sky_node.add_child(tower_batch)


func _spawn_streetlights_and_props(root: Node3D) -> void:
	var props := Node3D.new()
	props.name = "StreetProps"
	root.add_child(props)

	# Streetlights cleanly on inner block sidewalk edges (1.1m from curb, never in roads!)
	for bx in BLOCK_CENTERS:
		for bz in BLOCK_CENTERS:
			var lamp_spots := [
				{"pos": Vector3(bx - BLOCK_HALF + 1.1, SIDEWALK_HEIGHT, bz - 10.0), "rot": -PI * 0.5},
				{"pos": Vector3(bx + BLOCK_HALF - 1.1, SIDEWALK_HEIGHT, bz + 10.0), "rot": PI * 0.5},
				{"pos": Vector3(bx - 10.0, SIDEWALK_HEIGHT, bz - BLOCK_HALF + 1.1), "rot": PI},
				{"pos": Vector3(bx + 10.0, SIDEWALK_HEIGHT, bz + BLOCK_HALF - 1.1), "rot": 0.0},
			]
			for idx in lamp_spots.size():
				var ls: Dictionary = lamp_spots[idx]
				if _lamp_scene:
					var lamp := _lamp_scene.instantiate()
					lamp.position = ls["pos"]
					lamp.rotation.y = ls["rot"]
					props.add_child(lamp)

					var omni := OmniLight3D.new()
					omni.position = ls["pos"] + Vector3(0.0, 5.6, 0.0)
					omni.light_color = Color(1.0, 0.80, 0.50)
					omni.light_energy = 1.35
					omni.omni_range = 15.5
					omni.omni_attenuation = 1.5
					omni.shadow_enabled = false
					props.add_child(omni)
					_streetlights.append({"light": omni})

			# Palms cleanly along sidewalk medians (2.0m inside curb, clear of corners & intersections)
			var palm_spots := [
				Vector3(bx - BLOCK_HALF + 1.8, SIDEWALK_HEIGHT, bz),
				Vector3(bx + BLOCK_HALF - 1.8, SIDEWALK_HEIGHT, bz),
			]
			for p_pos in palm_spots:
				if _palm_scene:
					var palm := _palm_scene.instantiate()
					palm.position = p_pos
					palm.rotation.y = randf() * TAU
					props.add_child(palm)
					_add_trunk_collider(props, p_pos, 0.28)

	# Roadside Indian Tea Stalls on 2 central sidewalk corners!
	var stall_spots := [
		{"pos": Vector3(-12.5, SIDEWALK_HEIGHT, 19.2), "rot": 0.0},
		{"pos": Vector3(19.2, SIDEWALK_HEIGHT, -12.5), "rot": PI * 0.5},
	]
	if _indian_bazaar_scene == null:
		for st in stall_spots:
			if _tea_scene:
				var stall := _tea_scene.instantiate()
				stall.position = st["pos"]
				stall.rotation.y = st["rot"]
				props.add_child(stall)
				var sb := StaticBody3D.new()
				sb.position = st["pos"] + Vector3(0.0, 0.8, 0.0)
				var col := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(2.6, 1.6, 1.2)
				col.shape = box
				sb.add_child(col)
				props.add_child(sb)

				var bulb_l := OmniLight3D.new()
				bulb_l.position = st["pos"] + Vector3(0.0, 2.2, 0.0)
				bulb_l.light_color = Color(1.0, 0.78, 0.44)
				bulb_l.light_energy = 1.2
				bulb_l.omni_range = 7.5
				bulb_l.shadow_enabled = false
				props.add_child(bulb_l)
				_store_lights.append(bulb_l)


func _spawn_npcs(root: Node3D) -> void:
	if _npc_scene == null:
		return
	var npcs_node := Node3D.new()
	npcs_node.name = "Pedestrians"
	root.add_child(npcs_node)

	var shirt_palette := [
		Color(0.76, 0.36, 0.18),
		Color(0.18, 0.46, 0.62),
		Color(0.24, 0.54, 0.32),
		Color(0.68, 0.56, 0.18),
		Color(0.56, 0.22, 0.44),
	]

	# Clean unobstructed sidewalk patrol loops around each of the 4 inner blocks (inset 2.6m from curb)
	var idx := 0
	for bx in BLOCK_CENTERS:
		for bz in BLOCK_CENTERS:
			var r := BLOCK_HALF - 2.6
			var loop: Array[Vector3] = [
				Vector3(bx - r, SIDEWALK_HEIGHT, bz - r),
				Vector3(bx + r, SIDEWALK_HEIGHT, bz - r),
				Vector3(bx + r, SIDEWALK_HEIGHT, bz + r),
				Vector3(bx - r, SIDEWALK_HEIGHT, bz + r),
			]
			for k in 3:
				var npc := _npc_scene.instantiate()
				npcs_node.add_child(npc)
				npc.setup_patrol(loop, k, 1.45 + (idx % 3) * 0.22, shirt_palette[idx % shirt_palette.size()])
				idx += 1
