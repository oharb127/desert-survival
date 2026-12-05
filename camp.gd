extends Node

const FIRE_HOURS = 8.0
const FIRE_OFFSET = Vector3(3.5, 0.0, 0.0)
const TENT_RADIUS = 10.0
const OPEN_SLEEP_QUALITY = 0.8
const TENT_SLEEP_QUALITY = 1.3
const FIRE_SLEEP_BONUS = 0.2

var tent = null
var fire = null
var fire_light = null
var fire_flame = null
var fire_until = -1.0
var _t = 0.0

func now():
	return (Clock.day - 1) * 24.0 + Clock.time_of_day

func _player():
	var scene = get_tree().current_scene
	if scene == null:
		return null
	return scene.get_node_or_null("Player")

func _msg(text):
	ScenarioManager.message.emit(text)

func has_tent():
	return tent != null and is_instance_valid(tent)

func fire_active():
	return fire != null and is_instance_valid(fire) and now() < fire_until

func fire_position():
	if not has_tent():
		return Vector3.ZERO
	return tent.global_position + FIRE_OFFSET

func near_tent(radius = TENT_RADIUS):
	var p = _player()
	if p == null or not has_tent():
		return false
	return p.global_position.distance_to(tent.global_position) < radius

func near_fire(radius = 12.0):
	var p = _player()
	if p == null or not fire_active():
		return false
	return p.global_position.distance_to(fire_position()) < radius

func sleep_quality():
	if not near_tent():
		return OPEN_SLEEP_QUALITY
	var q = TENT_SLEEP_QUALITY
	if near_fire(12.0):
		q += FIRE_SLEEP_BONUS
	return q

func _input(event):
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if Stats.is_dead() or Stats.sleeping or Stats.menu_open:
		return
	if event.keycode == KEY_C:
		_toggle_tent()
	elif event.keycode == KEY_F:
		_light_fire()

func _process(delta):
	_t += delta
	if fire != null and is_instance_valid(fire):
		if now() >= fire_until:
			_remove_fire()
			_msg("Your fire has burned out.")
		else:
			fire_light.light_energy = 2.4 + sin(_t * 9.0) * 0.3 + randf() * 0.25
			var s = 1.0 + sin(_t * 12.0) * 0.12
			fire_flame.scale = Vector3(s, 1.0 + sin(_t * 7.0) * 0.2, s)

func _toggle_tent():
	var p = _player()
	if p == null:
		return
	if has_tent():
		if p.global_position.distance_to(tent.global_position) < TENT_RADIUS:
			_pack_up()
		else:
			_msg("Your camp is too far away to pack up (%d m)." % int(p.global_position.distance_to(tent.global_position)))
		return
	if not Inventory.has_item("camp_kit"):
		_msg("You need a camp kit to set up camp.")
		return
	Inventory.remove("camp_kit", 1)
	var fwd = -p.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var pos = p.global_position + fwd * 4.0
	pos.y = 0.0
	_build_tent(pos)
	_msg("You set up camp.\nPress F to light a fire (needs firewood). Sleep (Z) near the tent to rest better.")

func _pack_up():
	_remove_fire()
	if has_tent():
		tent.queue_free()
	tent = null
	var left = Inventory.add("camp_kit", 1)
	if left > 0:
		_msg("You pack up camp, but your backpack is full. The kit is left behind.")
	else:
		_msg("You pack up camp.")

func _light_fire():
	var p = _player()
	if p == null:
		return
	if not has_tent():
		_msg("Set up camp first (C).")
		return
	if p.global_position.distance_to(tent.global_position) > 12.0:
		_msg("Get closer to your camp.")
		return
	if fire_active():
		_msg("The fire is already burning.")
		return
	if not Inventory.has_item("firewood"):
		_msg("You need firewood to light a fire.")
		return
	Inventory.remove("firewood", 1)
	fire_until = now() + FIRE_HOURS
	_build_fire()
	_msg("You light a fire. It will burn for about %d hours." % int(FIRE_HOURS))

func _build_tent(pos):
	var scene = get_tree().current_scene
	var root = Node3D.new()
	var mesh = MeshInstance3D.new()
	var prism = PrismMesh.new()
	prism.size = Vector3(3.0, 2.0, 3.2)
	mesh.mesh = prism
	mesh.position = Vector3(0.0, 1.0, 0.0)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color("7a6a48")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = mat
	root.add_child(mesh)
	scene.add_child(root)
	root.global_position = pos
	tent = root

func _build_fire():
	_free_fire_nodes()
	var scene = get_tree().current_scene
	var root = Node3D.new()

	var ring = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.7
	cyl.bottom_radius = 0.8
	cyl.height = 0.25
	ring.mesh = cyl
	var rmat = StandardMaterial3D.new()
	rmat.albedo_color = Color(0.15, 0.13, 0.12)
	ring.material_override = rmat
	ring.position = Vector3(0.0, 0.12, 0.0)
	root.add_child(ring)

	var flame = MeshInstance3D.new()
	var sph = SphereMesh.new()
	sph.radius = 0.3
	sph.height = 0.7
	flame.mesh = sph
	var fmat = StandardMaterial3D.new()
	fmat.albedo_color = Color("ff8a20")
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.material_override = fmat
	flame.position = Vector3(0.0, 0.55, 0.0)
	root.add_child(flame)

	var light = OmniLight3D.new()
	light.light_color = Color("ff9a3c")
	light.omni_range = 18.0
	light.light_energy = 2.5
	light.shadow_enabled = true
	light.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(light)

	scene.add_child(root)
	root.global_position = fire_position()
	fire = root
	fire_light = light
	fire_flame = flame

func _free_fire_nodes():
	if fire != null and is_instance_valid(fire):
		fire.queue_free()
	fire = null
	fire_light = null
	fire_flame = null

func _remove_fire():
	_free_fire_nodes()
	fire_until = -1.0

func to_dict():
	if not has_tent():
		return {}
	var p = tent.global_position
	return {"tent": [p.x, p.y, p.z], "fire_until": fire_until}

func from_dict(d):
	_free_fire_nodes()
	if has_tent():
		tent.queue_free()
	tent = null
	fire_until = -1.0
	if not d.has("tent"):
		return
	var p = d["tent"]
	_build_tent(Vector3(p[0], p[1], p[2]))
	var fu = float(d.get("fire_until", -1.0))
	if fu > now():
		fire_until = fu
		_build_fire()
