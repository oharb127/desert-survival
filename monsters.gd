extends Node

const CHECK_SECONDS = 8.0
const STALKER_COOLDOWN = 60.0
const STALKER_NIGHT_CHANCE = 0.12
const STALKER_UNSTABLE_CHANCE = 0.25
const SPRINT_NOISE_MULT = 1.5
const MAX_PHANTOMS = 2
const PHANTOM_START_STABILITY = 60.0

var player = null
var stalker = null
var phantoms = []
var _check_timer = 0.0
var _cooldown = 20.0
var _phantom_timer = 8.0
var _sprint_memory = 0.0

func _input(event):
	if not Routes.DEBUG:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F8:
			spawn_stalker()
		elif event.keycode == KEY_F9:
			spawn_phantom()

func _process(delta):
	var scene = get_tree().current_scene
	if scene == null or not scene.has_node("Player"):
		return
	player = scene.get_node("Player")
	if Stats.is_dead():
		return
	if Stats.sprinting:
		_sprint_memory = 6.0
	else:
		_sprint_memory = max(_sprint_memory - delta, 0.0)
	_update_stalker_spawn(delta)
	_update_phantoms(delta)
	_wake_if_stalker_near()

func _update_stalker_spawn(delta):
	if stalker != null and not is_instance_valid(stalker):
		stalker = null
		_cooldown = STALKER_COOLDOWN
	if stalker != null:
		return
	_cooldown = max(_cooldown - delta * max(Clock.time_scale, 1.0), 0.0)
	if _cooldown > 0.0:
		return
	_check_timer += delta * max(Clock.time_scale, 1.0)
	if _check_timer < CHECK_SECONDS:
		return
	_check_timer = 0.0
	var chance = Perception.night_factor() * STALKER_NIGHT_CHANCE
	chance += Perception.distortion * STALKER_UNSTABLE_CHANCE
	if _sprint_memory > 0.0 and chance > 0.0:
		chance *= SPRINT_NOISE_MULT
	if Camp.near_fire(22.0):
		chance *= 0.2
	if randf() < chance:
		spawn_stalker()

func spawn_stalker():
	if stalker != null and is_instance_valid(stalker):
		return
	if player == null:
		return
	var back = player.global_transform.basis.z
	back.y = 0.0
	back = back.normalized().rotated(Vector3.UP, randf_range(-1.8, 1.8))
	var pos = player.global_position + back * 55.0
	pos.y = 1.5
	var body = CharacterBody3D.new()
	body.set_script(load("res://stalker.gd"))
	body.target = player
	get_tree().current_scene.add_child(body)
	body.global_position = pos
	stalker = body
	print("Stalker spawned at ", pos)

func _update_phantoms(delta):
	var alive = []
	for p in phantoms:
		if not is_instance_valid(p["node"]):
			continue
		p["age"] += delta
		var d = p["node"].global_position.distance_to(player.global_position)
		if p["age"] >= p["ttl"] or d < 9.0:
			if d < 9.0:
				Perception.add_spike(0.25)
			p["node"].queue_free()
			continue
		var c = p["mat"].albedo_color
		c.a = 0.3 + 0.15 * sin(p["age"] * 6.0)
		p["mat"].albedo_color = c
		alive.append(p)
	phantoms = alive

	_phantom_timer -= delta
	if _phantom_timer <= 0.0:
		_phantom_timer = randf_range(6.0, 14.0)
		if Perception.stability < PHANTOM_START_STABILITY and phantoms.size() < MAX_PHANTOMS:
			if randf() < clamp(Perception.distortion * 1.5, 0.0, 1.0):
				spawn_phantom()

func spawn_phantom():
	if player == null:
		return
	var forward = -player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8))
	var pos = player.global_position + forward * randf_range(25.0, 40.0)
	pos.y = 1.1
	var mesh = MeshInstance3D.new()
	var cap = CapsuleMesh.new()
	cap.radius = 0.4
	cap.height = 2.0
	mesh.mesh = cap
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.04, 0.4)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = mat
	get_tree().current_scene.add_child(mesh)
	mesh.global_position = pos
	phantoms.append({"node": mesh, "mat": mat, "age": 0.0, "ttl": randf_range(7.0, 14.0)})
	print("Phantom at ", pos)

func _wake_if_stalker_near():
	if not Stats.sleeping:
		return
	if stalker == null or not is_instance_valid(stalker):
		return
	if Camp.near_fire(12.0):
		return
	if stalker.global_position.distance_to(player.global_position) < 25.0:
		Stats.wake_up()
		Perception.add_spike(0.5)
		ScenarioManager.message.emit("Something wakes you. It is close.")
