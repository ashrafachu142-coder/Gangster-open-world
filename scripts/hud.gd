extends Node
## Responsive HUD (CanvasLayer 10) + Title/Settings Modal (CanvasLayer 20) with ChakraPetch typography and PillowfortGamepad support.

const MinimapScript = preload("res://scripts/minimap.gd")

class TouchMoveStick extends Control:
	var _touch_index := -1
	var _stick := Vector2.ZERO
	var _radius := 58.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			if touch.pressed and _touch_index == -1:
				_touch_index = touch.index
				_update_stick(touch.position)
				accept_event()
			elif not touch.pressed and touch.index == _touch_index:
				_touch_index = -1
				_stick = Vector2.ZERO
				_apply_actions()
				queue_redraw()
				accept_event()
		elif event is InputEventScreenDrag:
			var drag := event as InputEventScreenDrag
			if drag.index == _touch_index:
				_update_stick(drag.position)
				accept_event()

	func _update_stick(pos: Vector2) -> void:
		var center := size * 0.5
		var delta := pos - center
		_stick = delta.limit_length(_radius) / _radius
		if _stick.length() < 0.16:
			_stick = Vector2.ZERO
		else:
			var strength := inverse_lerp(0.16, 1.0, _stick.length())
			_stick = _stick.normalized() * strength
		_apply_actions()
		queue_redraw()

	func _set_action_strength(action: String, strength: float) -> void:
		Input.action_release(action)
		if strength > 0.01:
			Input.action_press(action, clampf(strength, 0.0, 1.0))

	func _apply_actions() -> void:
		_set_action_strength("move_left", maxf(-_stick.x, 0.0))
		_set_action_strength("move_right", maxf(_stick.x, 0.0))
		_set_action_strength("move_forward", maxf(-_stick.y, 0.0))
		_set_action_strength("move_back", maxf(_stick.y, 0.0))

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, _radius + 9.0, Color(0.035, 0.055, 0.085, 0.48))
		draw_arc(center, _radius, 0.0, TAU, 48, Color(0.62, 0.82, 0.96, 0.72), 2.0, true)
		draw_circle(center + _stick * _radius, 25.0, Color(0.36, 0.68, 0.94, 0.86))
		draw_arc(center + _stick * _radius, 25.0, 0.0, TAU, 32, Color(0.88, 0.96, 1.0, 0.9), 2.0, true)

	func _exit_tree() -> void:
		_stick = Vector2.ZERO
		_apply_actions()


var _camera_rig: Node3D
var _audio_mgr: Node

var _hud_layer: CanvasLayer
var _modal_layer: CanvasLayer

var _font_bold: FontVariation
var _font_reg: FontVariation
var _theme: Theme

# HUD refs
var _minimap: Control
var _district_lbl: Label
var _credits_lbl: Label
var _objective_lbl: Label
var _time_btn: Button
var _rain_btn: Button
var _quality_btn: Button
var _pause_btn: Button
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _veh_panel: PanelContainer
var _speed_lbl: Label
var _veh_name_lbl: Label

# Modal refs
var _title_panel: PanelContainer
var _pause_panel: PanelContainer
var _qual_buttons: Array[Button] = []
var _time_buttons: Array[Button] = []
var _rain_toggle_btn: Button
var _mute_btn: Button


func setup(camera_rig: Node3D, audio_mgr: Node) -> void:
	_camera_rig = camera_rig
	_audio_mgr = audio_mgr
	_refresh_all()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_theme()
	_build_hud()
	_build_modals()

	GameState.credits_changed.connect(func(_c: int): _refresh_credits())
	GameState.contract_updated.connect(_refresh_objective)
	GameState.time_preset_changed.connect(func(_i: int): _refresh_env_pills())
	GameState.weather_changed.connect(func(_r: bool): _refresh_env_pills())
	GameState.quality_changed.connect(func(_q: int): _refresh_env_pills())
	GameState.vehicle_changed.connect(_on_vehicle_changed)

	_show_title_screen()


func _build_native_touch_controls(root: Control) -> void:
	# Native Android uses one analogue movement stick plus three action buttons.
	# This avoids the old four-button D-pad's binary movement and poor diagonals.
	if OS.get_name() != "Android":
		return

	var stick := TouchMoveStick.new()
	stick.name = "MovementJoystick"
	stick.anchor_left = 0.0
	stick.anchor_right = 0.0
	stick.anchor_top = 1.0
	stick.anchor_bottom = 1.0
	stick.offset_left = 18.0
	stick.offset_right = 166.0
	stick.offset_top = -166.0
	stick.offset_bottom = -18.0
	root.add_child(stick)

	var controls := [
		{"label":"JUMP","action":"jump","x":-82.0,"y":-222.0},
		{"label":"RUN","action":"sprint","x":-82.0,"y":-146.0},
		{"label":"USE","action":"interact","x":-82.0,"y":-70.0}
	]
	for item in controls:
		var btn := Button.new()
		btn.text = item.label
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(66, 62)
		btn.modulate = Color(1, 1, 1, 0.82)
		btn.anchor_left = 1.0
		btn.anchor_right = 1.0
		btn.anchor_top = 1.0
		btn.anchor_bottom = 1.0
		btn.offset_left = float(item.x)
		btn.offset_right = float(item.x) + 66.0
		btn.offset_top = float(item.y)
		btn.offset_bottom = float(item.y) + 62.0
		btn.add_theme_font_size_override("font_size", 14)
		var action := String(item.action)
		btn.button_down.connect(_press_native_action.bind(action))
		btn.button_up.connect(_release_native_action.bind(action))
		root.add_child(btn)

func _press_native_action(action: String) -> void:
	Input.action_press(action)


func _release_native_action(action: String) -> void:
	Input.action_release(action)


func _make_font(ttf_path: String) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = load(ttf_path)
	fv.fallbacks = [
		load("res://assets/fonts/NotoSansSymbols2-Regular.ttf"),
		load("res://assets/fonts/NotoEmoji-Regular.ttf"),
	]
	return fv


func _make_panel_style(bg: Color, border: Color, radius: int = 8, pad_h: int = 14, pad_v: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 6
	return sb


func _build_theme() -> void:
	_font_bold = _make_font("res://assets/fonts/ChakraPetch-Bold.ttf")
	_font_reg = _make_font("res://assets/fonts/ChakraPetch-Regular.ttf")

	_theme = Theme.new()
	_theme.default_font = _font_reg
	_theme.default_font_size = 16

	_theme.set_stylebox("panel", "PanelContainer", _make_panel_style(Color(0.06, 0.08, 0.12, 0.86), Color(0.18, 0.72, 0.85, 0.55)))

	var btn_norm := _make_panel_style(Color(0.10, 0.14, 0.20, 0.92), Color(0.22, 0.78, 0.90, 0.70), 6, 14, 8)
	var btn_hov := _make_panel_style(Color(0.14, 0.22, 0.30, 0.98), Color(0.32, 0.92, 1.0, 0.95), 6, 14, 8)
	var btn_prs := _make_panel_style(Color(0.16, 0.48, 0.58, 0.98), Color(1.0, 0.76, 0.22, 1.0), 6, 14, 8)
	_theme.set_stylebox("normal", "Button", btn_norm)
	_theme.set_stylebox("hover", "Button", btn_hov)
	_theme.set_stylebox("pressed", "Button", btn_prs)
	_theme.set_stylebox("focus", "Button", btn_hov)
	_theme.set_font("font", "Button", _font_bold)
	_theme.set_font_size("font_size", "Button", 15)
	_theme.set_color("font_color", "Button", Color(0.94, 0.97, 1.0))


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 18)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.theme = _theme
	_hud_layer.add_child(margin)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root)
	_build_native_touch_controls(root)

	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.add_theme_constant_override("separation", 14)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_bar)

	# TOP-LEFT: Minimap + District + Credits
	var tl_vbox := VBoxContainer.new()
	tl_vbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tl_vbox.add_theme_constant_override("separation", 8)
	tl_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(tl_vbox)

	var map_frame := PanelContainer.new()
	map_frame.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.06, 0.09, 0.85), Color(0.20, 0.82, 0.92, 0.70), 8, 4, 4))
	map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_vbox.add_child(map_frame)

	_minimap = Control.new()
	_minimap.set_script(MinimapScript)
	_minimap.custom_minimum_size = Vector2(150, 150)
	map_frame.add_child(_minimap)

	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.11, 0.86), Color(0.20, 0.78, 0.88, 0.45), 6, 12, 6))
	info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_vbox.add_child(info_panel)

	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 2)
	info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_panel.add_child(info_box)

	_district_lbl = Label.new()
	_district_lbl.add_theme_font_override("font", _font_bold)
	_district_lbl.add_theme_font_size_override("font_size", 15)
	_district_lbl.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0))
	info_box.add_child(_district_lbl)

	_credits_lbl = Label.new()
	_credits_lbl.add_theme_font_override("font", _font_bold)
	_credits_lbl.add_theme_font_size_override("font_size", 17)
	_credits_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.22))
	info_box.add_child(_credits_lbl)

	# TOP-CENTER: Active Contract Objective (expands cleanly between minimap and buttons)
	var obj_panel := PanelContainer.new()
	obj_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	obj_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	obj_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.08, 0.12, 0.86), Color(1.0, 0.76, 0.20, 0.70), 8, 14, 8))
	obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(obj_panel)

	_objective_lbl = Label.new()
	_objective_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objective_lbl.add_theme_font_override("font", _font_bold)
	_objective_lbl.add_theme_font_size_override("font_size", 15)
	_objective_lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
	obj_panel.add_child(_objective_lbl)

	# TOP-RIGHT: Time / Rain / Quality / Menu quick pills
	var tr_hbox := HBoxContainer.new()
	tr_hbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tr_hbox.add_theme_constant_override("separation", 6)
	tr_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	top_bar.add_child(tr_hbox)

	_time_btn = _make_hud_btn("Time", func():
		GameState.cycle_time_preset()
		GameState.play_sfx("ui_click")
	)
	_rain_btn = _make_hud_btn("Rain", func():
		GameState.toggle_rain()
		GameState.play_sfx("ui_click")
	)
	_quality_btn = _make_hud_btn("Quality", func():
		_open_pause_menu()
		GameState.play_sfx("ui_click")
	)
	_pause_btn = _make_hud_btn("Menu", func():
		_open_pause_menu()
		GameState.play_sfx("ui_click")
	)
	tr_hbox.add_child(_time_btn)
	tr_hbox.add_child(_rain_btn)
	tr_hbox.add_child(_quality_btn)
	tr_hbox.add_child(_pause_btn)

	# BOTTOM-CENTER: Interaction prompt + Vehicle Speedometer (clear of bottom-left/right touch corners!)
	var bc_vbox := VBoxContainer.new()
	bc_vbox.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bc_vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bc_vbox.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bc_vbox.add_theme_constant_override("separation", 8)
	bc_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bc_vbox)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.12, 0.16, 0.92), Color(0.22, 0.92, 1.0, 0.90), 8, 18, 8))
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.visible = false
	bc_vbox.add_child(_prompt_panel)

	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_override("font", _font_bold)
	_prompt_lbl.add_theme_font_size_override("font_size", 16)
	_prompt_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0))
	_prompt_panel.add_child(_prompt_lbl)

	_veh_panel = PanelContainer.new()
	_veh_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.08, 0.12, 0.88), Color(1.0, 0.76, 0.22, 0.78), 8, 20, 8))
	_veh_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veh_panel.visible = false
	bc_vbox.add_child(_veh_panel)

	var vh_box := HBoxContainer.new()
	vh_box.add_theme_constant_override("separation", 18)
	vh_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veh_panel.add_child(vh_box)

	_veh_name_lbl = Label.new()
	_veh_name_lbl.add_theme_font_override("font", _font_reg)
	_veh_name_lbl.add_theme_font_size_override("font_size", 15)
	_veh_name_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	vh_box.add_child(_veh_name_lbl)

	_speed_lbl = Label.new()
	_speed_lbl.add_theme_font_override("font", _font_bold)
	_speed_lbl.add_theme_font_size_override("font_size", 22)
	_speed_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
	vh_box.add_child(_speed_lbl)


func _make_hud_btn(text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(cb)
	return btn


func _build_modals() -> void:
	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 20
	add_child(_modal_layer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.theme = _theme
	_modal_layer.add_child(center)

	# TITLE PANEL
	_title_panel = PanelContainer.new()
	_title_panel.custom_minimum_size = Vector2(520, 0)
	_title_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.11, 0.90), Color(0.20, 0.86, 0.96, 0.85), 12, 28, 26))
	center.add_child(_title_panel)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 14)
	_title_panel.add_child(tv)

	var title := Label.new()
	title.text = "NALLUR SYNDICATE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font_bold)
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(0.25, 0.94, 1.0))
	tv.add_child(title)

	var sub := Label.new()
	sub.text = "Nallur Urban Open World • Modern & Cyber-Tinged Streets"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_override("font", _font_reg)
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	tv.add_child(sub)

	var controls_lbl := Label.new()
	controls_lbl.text = "WASD / Arrows: Move & Drive  •  Mouse Drag: Look  •  Shift: Sprint\nSpace: Jump / Brake  •  E: Enter / Exit Vehicle  •  T: Time  •  R: Rain"
	controls_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_lbl.add_theme_font_size_override("font_size", 14)
	controls_lbl.add_theme_color_override("font_color", Color(0.80, 0.86, 0.92))
	tv.add_child(controls_lbl)

	var play_btn := Button.new()
	play_btn.text = "ENTER NALLUR"
	play_btn.custom_minimum_size = Vector2(240, 48)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play_btn.add_theme_font_size_override("font_size", 20)
	play_btn.pressed.connect(func():
		GameState.play_sfx("ui_click")
		_start_game()
	)
	tv.add_child(play_btn)

	# PAUSE / GRAPHICS QUALITY MODAL
	_pause_panel = PanelContainer.new()
	_pause_panel.custom_minimum_size = Vector2(540, 0)
	_pause_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.11, 0.94), Color(1.0, 0.76, 0.22, 0.85), 12, 26, 22))
	_pause_panel.visible = false
	center.add_child(_pause_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(pv)

	var p_hdr := Label.new()
	p_hdr.text = "SYSTEM & GRAPHICS SETTINGS"
	p_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_hdr.add_theme_font_override("font", _font_bold)
	p_hdr.add_theme_font_size_override("font_size", 24)
	p_hdr.add_theme_color_override("font_color", Color(1.0, 0.80, 0.25))
	pv.add_child(p_hdr)

	# Quality row
	var q_lbl := Label.new()
	q_lbl.text = "Graphics Quality (Shadows, Fog, Particles & Render Scale)"
	q_lbl.add_theme_font_size_override("font_size", 15)
	pv.add_child(q_lbl)

	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 8)
	pv.add_child(q_row)
	_qual_buttons.clear()
	for qi in GameState.QUALITY_NAMES.size():
		var qb := Button.new()
		qb.text = GameState.QUALITY_NAMES[qi]
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var level := qi
		qb.pressed.connect(func():
			GameState.set_quality(level)
			GameState.play_sfx("ui_click")
			_refresh_modal_highlights()
		)
		q_row.add_child(qb)
		_qual_buttons.append(qb)

	# Time of day row
	var t_lbl := Label.new()
	t_lbl.text = "Time of Day"
	t_lbl.add_theme_font_size_override("font_size", 15)
	pv.add_child(t_lbl)

	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 8)
	pv.add_child(t_row)
	_time_buttons.clear()
	for ti in GameState.TIME_NAMES.size():
		var tb := Button.new()
		tb.text = GameState.TIME_NAMES[ti]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tidx := ti
		tb.pressed.connect(func():
			GameState.set_time_preset(tidx)
			GameState.play_sfx("ui_click")
			_refresh_modal_highlights()
		)
		t_row.add_child(tb)
		_time_buttons.append(tb)

	# Weather & Audio row
	var wa_row := HBoxContainer.new()
	wa_row.add_theme_constant_override("separation", 10)
	pv.add_child(wa_row)

	_rain_toggle_btn = Button.new()
	_rain_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rain_toggle_btn.pressed.connect(func():
		GameState.toggle_rain()
		GameState.play_sfx("ui_click")
		_refresh_modal_highlights()
	)
	wa_row.add_child(_rain_toggle_btn)

	_mute_btn = Button.new()
	_mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mute_btn.pressed.connect(func():
		if _audio_mgr and _audio_mgr.has_method("toggle_mute"):
			_audio_mgr.toggle_mute()
		GameState.play_sfx("ui_click")
		_refresh_modal_highlights()
	)
	wa_row.add_child(_mute_btn)

	var resume_btn := Button.new()
	resume_btn.text = "RESUME GAME"
	resume_btn.custom_minimum_size = Vector2(220, 44)
	resume_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	resume_btn.pressed.connect(func():
		GameState.play_sfx("ui_click")
		_close_pause_menu()
	)
	pv.add_child(resume_btn)


func _show_title_screen() -> void:
	GameState.is_playing = false
	GameState.is_paused = false
	get_tree().paused = false
	_hud_layer.visible = false
	_title_panel.visible = true
	_pause_panel.visible = false
	PillowfortGamepad.clear_controls()


func _start_game() -> void:
	_title_panel.visible = false
	_pause_panel.visible = false
	_hud_layer.visible = true
	GameState.is_playing = true
	GameState.is_paused = false
	get_tree().paused = false
	_sync_gamepad_controls()
	_refresh_all()


func toggle_pause_menu() -> void:
	if not GameState.is_playing:
		return
	if _pause_panel.visible:
		_close_pause_menu()
	else:
		_open_pause_menu()


func _open_pause_menu() -> void:
	GameState.is_paused = true
	get_tree().paused = true
	_pause_panel.visible = true
	PillowfortGamepad.clear_controls()
	_refresh_modal_highlights()


func _close_pause_menu() -> void:
	_pause_panel.visible = false
	GameState.is_paused = false
	get_tree().paused = false
	_sync_gamepad_controls()


func _sync_gamepad_controls() -> void:
	if not GameState.is_playing or GameState.is_paused:
		PillowfortGamepad.clear_controls()
		return
	var look_cb := Callable(_camera_rig, "apply_look_delta") if is_instance_valid(_camera_rig) else Callable()
	if is_instance_valid(GameState.active_vehicle):
		PillowfortGamepad.set_controls({
			"dpad": "wasd",
			"a": {"label": "BRAKE", "key": "Space"},
			"x": {"label": "EXIT", "key": "X"},
			"y": {"label": "HORN", "key": "Y"},
		}, look_cb)
	else:
		PillowfortGamepad.set_controls({
			"dpad": "wasd",
			"a": {"label": "JUMP", "key": "Space"},
			"b": {"label": "RUN", "key": "Shift"},
			"x": {"label": "DRIVE", "key": "X"},
		}, look_cb)


func _on_vehicle_changed(_veh: Node) -> void:
	_sync_gamepad_controls()
	_refresh_vehicle_hud()


func _process(_delta: float) -> void:
	if not GameState.is_playing:
		return
	_refresh_dynamic_hud()


func _refresh_all() -> void:
	_refresh_credits()
	_refresh_objective()
	_refresh_env_pills()
	_refresh_vehicle_hud()
	_refresh_modal_highlights()


func _refresh_credits() -> void:
	if _credits_lbl:
		_credits_lbl.text = "Credits: INR %d  (%d Done)" % [GameState.credits, GameState.contracts_completed]


func _refresh_objective() -> void:
	_refresh_dynamic_hud()


func _refresh_env_pills() -> void:
	var t_idx := clampi(GameState.time_preset_idx, 0, 3)
	if _time_btn:
		_time_btn.text = "%s [T]" % GameState.TIME_NAMES[t_idx]
	if _rain_btn:
		_rain_btn.text = "Rain: %s [R]" % ("ON" if GameState.is_raining else "OFF")
	if _quality_btn:
		_quality_btn.text = "GFX: %s" % GameState.QUALITY_NAMES[GameState.quality_level]


func _refresh_vehicle_hud() -> void:
	var driving := is_instance_valid(GameState.active_vehicle)
	if _veh_panel:
		_veh_panel.visible = driving
	if driving and _veh_name_lbl:
		_veh_name_lbl.text = "%s  •  [E] Exit  •  [H] Horn" % GameState.active_vehicle.display_name


func _refresh_dynamic_hud() -> void:
	var target_node: Node3D = GameState.active_vehicle if is_instance_valid(GameState.active_vehicle) else GameState.player
	if is_instance_valid(target_node):
		var pos := target_node.global_position
		if _district_lbl:
			_district_lbl.text = "%s  •  %s" % [GameState.get_district_name(pos), GameState.TIME_CLOCKS[clampi(GameState.time_preset_idx, 0, 3)]]
		if _objective_lbl:
			var dist := int(round(Vector2(pos.x - GameState.active_objective_pos.x, pos.z - GameState.active_objective_pos.z).length()))
			_objective_lbl.text = "OBJECTIVE: %s (%dm)" % [GameState.active_objective_title, dist]

	var driving := is_instance_valid(GameState.active_vehicle)
	if driving and _speed_lbl:
		_speed_lbl.text = "%d km/h" % GameState.active_vehicle.get_speed_kmh()

	if _prompt_panel and _prompt_lbl:
		if not driving and is_instance_valid(GameState.nearby_vehicle):
			_prompt_panel.visible = true
			_prompt_lbl.text = "Press [E] to Drive %s" % GameState.nearby_vehicle.display_name
		else:
			_prompt_panel.visible = false


func _refresh_modal_highlights() -> void:
	for qi in _qual_buttons.size():
		var active := (qi == GameState.quality_level)
		_qual_buttons[qi].modulate = Color(1.0, 0.85, 0.35) if active else Color(0.78, 0.82, 0.88)
	for ti in _time_buttons.size():
		var active := (ti == GameState.time_preset_idx)
		_time_buttons[ti].modulate = Color(0.35, 0.95, 1.0) if active else Color(0.78, 0.82, 0.88)
	if _rain_toggle_btn:
		_rain_toggle_btn.text = "Weather: Rain ON" if GameState.is_raining else "Weather: Clear"
	if _mute_btn:
		_mute_btn.text = "Audio: Muted" if GameState.muted else "Audio: ON"
