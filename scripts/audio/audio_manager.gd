extends Node
## Sound playback: pooled 2D and positional 3D one-shots with random variation,
## crossfading music layers and looping ambience beds.

const SFX_DIR := "res://assets/audio/sfx/"
const POOL_3D := 24
const POOL_2D := 8
## Sound keys that have numbered variants (key_0.wav, key_1.wav ...)
const VARIANTS := {&"swing_light": 3, &"hit_metal": 3, &"footstep_stone": 4, &"footstep_earth": 3, &"footstep_wood": 3, &"enemy_grunt": 2}

var _streams: Dictionary = {}
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool2d: Array[AudioStreamPlayer] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_current: AudioStreamPlayer
var _music_track: StringName = &""
var _ambience: Dictionary = {}
var _sfx_bus := &"SFX"
var _quitting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Closing the window goes through quit_game() too, so sound is released before the tree is torn down.
	get_tree().auto_accept_quit = false
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = _sfx_bus
		p.max_distance = 60.0
		p.unit_size = 6.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 1.0
		add_child(p)
		_pool3d.append(p)
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = &"UI"
		add_child(p)
		_pool2d.append(p)
	_music_a = _make_music_player()
	_music_b = _make_music_player()
	_music_current = _music_a


func _make_music_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = &"Music"
	p.volume_db = -80.0
	add_child(p)
	return p


func stream(key: StringName) -> AudioStream:
	var file := String(key)
	if VARIANTS.has(key):
		file = "%s_%d" % [key, randi() % int(VARIANTS[key])]
	if _streams.has(file):
		return _streams[file]
	var path := SFX_DIR + file + ".wav"
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: missing sound '%s'" % path)
		_streams[file] = null
		return null
	var s: AudioStream = load(path)
	_streams[file] = s
	return s


func play_3d(key: StringName, at: Vector3, volume_db := 0.0, pitch_var := 0.08) -> void:
	var s := stream(key)
	if s == null or _quitting:
		return
	var p := _free_player_3d()
	p.stream = s
	p.global_position = at
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func play_2d(key: StringName, volume_db := 0.0) -> void:
	var s := stream(key)
	if s == null or _quitting:
		return
	for p in _pool2d:
		if not p.playing:
			p.stream = s
			p.volume_db = volume_db
			p.play()
			return
	_pool2d[0].stream = s
	_pool2d[0].play()


func _free_player_3d() -> AudioStreamPlayer3D:
	var oldest: AudioStreamPlayer3D = _pool3d[0]
	var oldest_pos := -1.0
	for p in _pool3d:
		if not p.playing:
			return p
		if p.get_playback_position() > oldest_pos:
			oldest_pos = p.get_playback_position()
			oldest = p
	return oldest  # voice stealing: reuse the sound that has played longest


func play_music(track: StringName, fade := 2.0) -> void:
	if track == _music_track or _quitting:
		return
	_music_track = track
	var next := _music_b if _music_current == _music_a else _music_a
	var prev := _music_current
	if track != &"":
		var path := "res://assets/audio/music/%s.wav" % track
		if not ResourceLoader.exists(path):
			push_warning("AudioManager: missing music %s" % path)
			return
		next.stream = load(path)
		next.volume_db = -40.0
		next.play()
		create_tween().tween_property(next, "volume_db", 0.0, fade)
	var t := create_tween()
	t.tween_property(prev, "volume_db", -80.0, fade)
	t.tween_callback(prev.stop)
	_music_current = next


func current_music() -> StringName:
	return _music_track


func set_ambience(key: StringName, volume_db: float, fade := 2.0) -> void:
	if _quitting:
		return
	var p: AudioStreamPlayer = _ambience.get(key)
	if p == null:
		var path := "res://assets/audio/ambience/%s.wav" % key
		if not ResourceLoader.exists(path):
			return
		p = AudioStreamPlayer.new()
		p.bus = &"Ambience"
		p.stream = load(path)
		p.volume_db = -60.0
		add_child(p)
		p.play()
		_ambience[key] = p
	create_tween().tween_property(p, "volume_db", volume_db, fade)


func stop_all_ambience(fade := 1.0) -> void:
	for k in _ambience:
		create_tween().tween_property(_ambience[k], "volume_db", -80.0, fade)


## Attach a looping positional emitter (fires, wind gaps) to a node.
func attach_loop(parent: Node3D, key: StringName, volume_db := -6.0, max_distance := 18.0) -> AudioStreamPlayer3D:
	var path := "res://assets/audio/ambience/%s.wav" % key
	if _quitting or not ResourceLoader.exists(path):
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.bus = _sfx_bus
	p.volume_db = volume_db
	p.max_distance = max_distance
	p.unit_size = 3.0
	p.autoplay = true
	parent.add_child(p)
	return p


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


## Quit the game cleanly. Players still running when the tree is torn down keep their playbacks
## registered with the AudioServer, and Godot reports them at exit as leaked instances and
## "resources still in use" (BUG-038). So every player is stopped, no new sound may start, and
## the audio thread gets a moment to release them before the tree quits.
func quit_game(exit_code := 0) -> void:
	if _quitting:
		return
	_quitting = true
	silence_all()
	await get_tree().create_timer(0.25, true, false, true).timeout
	get_tree().quit(exit_code)


## Stop every audio player in the tree (pools, music, ambience beds, attached loops).
func silence_all() -> void:
	var root := get_tree().root
	for type in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
		for p in root.find_children("*", type, true, false):
			p.stop()


func is_quitting() -> bool:
	return _quitting
