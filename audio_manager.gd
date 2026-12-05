extends Node

const AUDIO_DIR = "res://audio/"
const WIND_DAY_DB = -24.0
const WIND_NIGHT_DB = -12.0
const FOOTSTEP_DB = -14.0

var player = null
var wind
var heart
var step_player
var hit_player
var sting_player
var fire_player = null
var steps = []
var fire_stream = null
var growl_stream = null
var whisper_stream = null
var _step_timer = 0.0
var _stalker_seen = null
var _growl_player = null
var _growl_timer = 3.0
var _phantoms_seen = {}
var _muted = false

func _ready():
	wind = _make_player(_load_stream("wind_loop.wav", true), -80.0)
	heart = _make_player(_load_stream("heartbeat.wav", true), -80.0)
	step_player = _make_player(null, FOOTSTEP_DB)
	hit_player = _make_player(_load_stream("hit.wav"), -4.0)
	sting_player = _make_player(_load_stream("sting.wav"), -6.0)
	fire_stream = _load_stream("fire_loop.wav", true)
	growl_stream = _load_stream("growl.wav")
	whisper_stream = _load_stream("whisper.wav")
	for i in 3:
		var s = _load_stream("footstep_%d.wav" % (i + 1))
		if s != null:
			steps.append(s)
	if wind.stream != null:
		wind.play()
	if heart.stream != null:
		heart.play()

func _make_player(stream, db):
	var p = AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p

func _load_stream(file_name, loop = false):
	var path = AUDIO_DIR + file_name
	if not ResourceLoader.exists(path):
		print("Audio: missing ", path)
		return null
	var s = load(path)
	if loop and s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s

func play_hit():
	if hit_player != null and hit_player.stream != null:
		hit_player.play()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		_muted = not _muted
		AudioServer.set_bus_mute(0, _muted)
		ScenarioManager.message.emit("Sound off." if _muted else "Sound on.")

func _process(delta):
	var scene = get_tree().current_scene
	if scene == null or not scene.has_node("Player"):
		return
	player = scene.get_node("Player")
	_update_wind()
	_update_heart()
	_update_steps(delta)
	_update_fire()
	_update_stalker_audio(delta)
	_update_phantom_audio()

func _update_wind():
	if wind.stream == null:
		return
	var target = lerp(WIND_DAY_DB, WIND_NIGHT_DB, Perception.night_factor())
	target += Perception.distortion * 4.0
	if Stats.sleeping:
		target -= 8.0
	wind.volume_db = lerp(wind.volume_db, target, 0.05)
	wind.pitch_scale = 1.0 - Perception.distortion * 0.15

func _update_heart():
	if heart.stream == null:
		return
	var fear = Perception.distortion
	fear = max(fear, clamp((30.0 - Stats.stamina) / 30.0, 0.0, 1.0) * 0.7)
	fear = max(fear, clamp((40.0 - Stats.health) / 40.0, 0.0, 1.0))
	var st = Monsters.stalker
	if st != null and is_instance_valid(st):
		var d = st.global_position.distance_to(player.global_position)
		fear = max(fear, clamp(1.0 - d / 35.0, 0.0, 1.0))
	if Stats.sleeping or Stats.is_dead():
		fear = 0.0
	var target = -80.0
	if fear > 0.05:
		target = lerp(-34.0, -3.0, fear)
	heart.volume_db = lerp(heart.volume_db, target, 0.08)
	heart.pitch_scale = lerp(0.9, 1.7, fear)

func _update_steps(delta):
	if steps.is_empty() or Stats.sleeping or Stats.menu_open or Stats.is_dead():
		return
	var v = Vector2(player.velocity.x, player.velocity.z).length()
	if v < 0.5 or not player.is_on_floor():
		_step_timer = 0.0
		return
	var sprinting = v >= 6.5
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = 0.33 if sprinting else 0.55
		step_player.stream = steps[randi() % steps.size()]
		step_player.pitch_scale = randf_range(0.9, 1.1)
		step_player.volume_db = FOOTSTEP_DB + (3.0 if sprinting else 0.0)
		step_player.play()

func _update_fire():
	if fire_stream == null:
		return
	if Camp.fire_active():
		if fire_player == null or not is_instance_valid(fire_player):
			fire_player = AudioStreamPlayer3D.new()
			fire_player.stream = fire_stream
			fire_player.unit_size = 8.0
			fire_player.max_distance = 60.0
			fire_player.volume_db = -4.0
			add_child(fire_player)
			fire_player.play()
		fire_player.global_position = Camp.fire_position()
	elif fire_player != null and is_instance_valid(fire_player):
		fire_player.queue_free()
		fire_player = null

func _update_stalker_audio(delta):
	var st = Monsters.stalker
	if st == null or not is_instance_valid(st):
		_stalker_seen = null
		_growl_player = null
		return
	if st != _stalker_seen:
		_stalker_seen = st
		_growl_timer = randf_range(1.5, 3.0)
		if sting_player.stream != null:
			sting_player.play()
		if growl_stream != null:
			_growl_player = AudioStreamPlayer3D.new()
			_growl_player.stream = growl_stream
			_growl_player.unit_size = 10.0
			_growl_player.max_distance = 90.0
			_growl_player.volume_db = 2.0
			st.add_child(_growl_player)
	_growl_timer -= delta
	if _growl_timer <= 0.0:
		_growl_timer = randf_range(4.0, 9.0)
		if _growl_player != null and is_instance_valid(_growl_player):
			_growl_player.play()

func _update_phantom_audio():
	if whisper_stream == null:
		return
	if _phantoms_seen.size() > 200:
		_phantoms_seen.clear()
	for p in Monsters.phantoms:
		var node = p["node"]
		if not is_instance_valid(node):
			continue
		var id = node.get_instance_id()
		if _phantoms_seen.has(id):
			continue
		_phantoms_seen[id] = true
		var ap = AudioStreamPlayer3D.new()
		ap.stream = whisper_stream
		ap.unit_size = 6.0
		ap.max_distance = 60.0
		ap.volume_db = -3.0
		node.add_child(ap)
		ap.play()
