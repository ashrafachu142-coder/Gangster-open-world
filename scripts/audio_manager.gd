extends Node
## Manages background music, rain ambience, WebAudio gesture unlocking, and SFX playback.

var _music_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer
var _sfx_players: Dictionary = {}
var _audio_started: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_music_player = AudioStreamPlayer.new()
	var music_stream := load("res://assets/audio/nallur_theme.ogg")
	if music_stream is AudioStreamOggVorbis:
		(music_stream as AudioStreamOggVorbis).loop = true
	_music_player.stream = music_stream
	_music_player.volume_db = -10.0
	_music_player.autoplay = false
	add_child(_music_player)

	_rain_player = AudioStreamPlayer.new()
	var rain_stream := load("res://assets/audio/rain_loop.ogg")
	if rain_stream is AudioStreamOggVorbis:
		(rain_stream as AudioStreamOggVorbis).loop = true
	_rain_player.stream = rain_stream
	_rain_player.volume_db = -14.0
	_rain_player.autoplay = false
	add_child(_rain_player)

	var sfx_files := {
		"footstep": "res://assets/audio/footstep.wav",
		"jump": "res://assets/audio/jump.wav",
		"vehicle_door": "res://assets/audio/vehicle_door.wav",
		"horn": "res://assets/audio/horn.wav",
		"chime": "res://assets/audio/chime.wav",
		"ui_click": "res://assets/audio/ui_click.wav",
	}
	for k in sfx_files.keys():
		var p := AudioStreamPlayer.new()
		p.stream = load(sfx_files[k])
		p.volume_db = -6.0 if k != "footstep" else -13.0
		add_child(p)
		_sfx_players[k] = p

	GameState.sfx_requested.connect(_on_sfx_requested)
	GameState.weather_changed.connect(_on_weather_changed)

	_deferred_boot_audio()


func _deferred_boot_audio() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if not GameState.muted:
		_music_player.play()
		if GameState.is_raining:
			_rain_player.play()


func _input(event: InputEvent) -> void:
	if GameState.muted:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		if not _music_player.playing:
			_music_player.play()
		if GameState.is_raining and not _rain_player.playing:
			_rain_player.play()


func _on_weather_changed(raining: bool) -> void:
	if GameState.muted:
		return
	if raining:
		if not _rain_player.playing:
			_rain_player.play()
	else:
		_rain_player.stop()


func _on_sfx_requested(sfx_name: String) -> void:
	if GameState.muted:
		return
	var p: AudioStreamPlayer = _sfx_players.get(sfx_name)
	if p:
		if sfx_name == "footstep":
			p.pitch_scale = randf_range(0.92, 1.08)
		p.play()


func toggle_mute() -> void:
	GameState.muted = not GameState.muted
	if GameState.muted:
		_music_player.stop()
		_rain_player.stop()
	else:
		_music_player.play()
		if GameState.is_raining:
			_rain_player.play()
