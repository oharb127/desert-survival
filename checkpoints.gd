extends Node
# One checkpoint (cave / house / wreck / camp) every SPAWN_EVERY metres walked.
# Only one unvisited checkpoint exists at a time. Far ones are removed.
# E near it (called from player.gd): treasure, safe point, ambush, or nothing.

const SPAWN_EVERY = 100.0   # use 20.0 while testing, then back to 100.0
const SPAWN_MIN_DIST = 25.0
const SPAWN_MAX_DIST = 40.0
const DESPAWN_DIST = 130.0

var reach = 1.5  # metres from the object's EDGE (about 1 m gap, the player is 0.5 wide)

# weight = how often the type appears. outcomes = weights for treasure / safe / ambush / empty
const TYPES = {
	"cave": {
		"weight": 3.0, "name": "Cave",
		"found": "A dark cave mouth opens in the rocks ahead.",
		"outcomes": {"treasure": 0.30, "safe": 0.20, "ambush": 0.30, "empty": 0.20},
	},
	"house": {
		"weight": 3.0, "name": "Abandoned House",
		"found": "An abandoned house stands ahead.",
		"outcomes": {"treasure": 0.20, "safe": 0.30, "ambush": 0.15, "empty": 0.35},
	},
	"wreck": {
		"weight": 2.0, "name": "Wrecked Truck",
		"found": "A wrecked truck lies in the sand ahead.",
		"outcomes": {"treasure": 0.25, "safe": 0.10, "ambush": 0.15, "empty": 0.50},
	},
	"camp": {
		"weight": 2.0, "name": "Old Camp",
		"found": "The remains of a camp sit ahead.",
		"outcomes": {"treasure": 0.20, "safe": 0.35, "ambush": 0.20, "empty": 0.25},
	},
}

var placed = []
var _last_spawn_at = 0.0

func _pick_weighted(table):
	var total = 0.0
	for k in table:
		total += table[k]["weight"] if table[k] is Dictionary else table[k]
	var roll = randf() * total
	var last = ""
	for k in table:
		last = k
		var w = table[k]["weight"] if table[k] is Dictionary else table[k]
		if roll < w:
			return k
		roll -= w
	return last

func _unused_exists():
	for n in placed:
		if is_instance_valid(n) and not n.get_meta("used"):
			return true
	return false

func _process(_d):
	var p = ScenarioManager.player
	if p == null:
		return
	var total = ScenarioManager.total_traveled
	if total < _last_spawn_at:
		_last_spawn_at = total
	var i = placed.size() - 1
	while i >= 0:
		var n = placed[i]
		if not is_instance_valid(n):
			placed.remove_at(i)
		elif p.global_position.distance_to(n.global_position) > DESPAWN_DIST:
			n.queue_free()
			placed.remove_at(i)
		i -= 1
	if total - _last_spawn_at >= SPAWN_EVERY and not _unused_exists():
		_last_spawn_at = total
		_spawn(p)

func _spawn(p):
	var kind = _pick_weighted(TYPES)
	var forward = -p.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7))
	var pos = p.global_position + forward * randf_range(SPAWN_MIN_DIST, SPAWN_MAX_DIST)
	pos.y = 0.0
	var body = _build(kind, p.global_position - pos)
	body.set_meta("kind", kind)
	body.set_meta("used", false)
	get_tree().current_scene.add_child(body)
	body.global_position = pos
	placed.append(body)
	ScenarioManager.message.emit("%s\nWalk up to it and press E." % TYPES[kind]["found"])
	print("Checkpoint: ", kind, " at ", pos)

# ---------- reach / interaction ----------

func edge_distance(node, pos):
	# Horizontal distance from pos to the nearest edge of the node's collision shape.
	var shape_node = null
	for c in node.get_children():
		if c is CollisionShape3D:
			shape_node = c
			break
	var local = node.to_local(pos)
	if shape_node == null:
		return maxf(Vector2(local.x, local.z).length() - 0.9, 0.0)
	var sh = shape_node.shape
	var lp = local - shape_node.position
	if sh is BoxShape3D:
		var half = sh.size / 2.0
		var dx = maxf(absf(lp.x) - half.x, 0.0)
		var dz = maxf(absf(lp.z) - half.z, 0.0)
		return Vector2(dx, dz).length()
	if sh is CapsuleShape3D:
		return maxf(Vector2(lp.x, lp.z).length() - sh.radius, 0.0)
	return maxf(Vector2(lp.x, lp.z).length() - 1.0, 0.0)

func nearest_in_reach(pos):
	var best = null
	var best_d = reach
	for n in placed:
		if not is_instance_valid(n) or n.get_meta("used"):
			continue
		var d = edge_distance(n, pos)
		if d <= best_d:
			best_d = d
			best = n
	return best

func try_interact(p):
	var best = nearest_in_reach(p.global_position)
	if best != null:
		_resolve(best)
		return true
	return false

# ---------- outcomes ----------

func _loot_lines(res):
	var out = []
	for g in res["got"]:
		out.append(g)
	for l in res["lost"]:
		out.append("No room for: " + l)
	if out.is_empty():
		out.append("Nothing useful")
	return out

func _resolve(node):
	node.set_meta("used", true)
	var kind = node.get_meta("kind")
	var def = TYPES[kind]
	var outcome = _pick_weighted(def["outcomes"])
	if outcome == "treasure":
		var res = Inventory.add_many(Items.roll_loot({"hydration": 30, "hunger": 25}, "cache"))
		ScenePopup.show_scene("loot", def["name"], "You pry something loose and find a hidden stash.", _loot_lines(res))
	elif outcome == "safe":
		Stats.change("health", 10)
		Stats.change("stamina", 25)
		var safe_lines = ["+10 health", "+25 stamina"]
		var clue = Clues.add_random_clue(def["name"])
		if clue != null:
			safe_lines.append("New note added to your journal (J)")
			ScenePopup.show_scene("letter", def["name"], "A sheltered spot, quiet enough to rest. Tucked away, you find a note:\n\n" + clue["text"], safe_lines)
		else:
			ScenePopup.show_scene("rest", def["name"], "A sheltered spot, quiet enough to rest. You catch your breath.", safe_lines)
	elif outcome == "ambush":
		var dmg = randi_range(10, 25)
		Stats.change("health", -dmg)
		var lost = Inventory.take_random(1)
		var trap_lines = ["-%d health" % dmg]
		for item in lost:
			trap_lines.append("Taken: " + item)
		Audio.play_hit()
		ScenePopup.show_scene("ambush", def["name"], "It was a trap. Someone jumps out of the dark.", trap_lines)
	else:
		var res2 = Inventory.add_many(Items.roll_loot({"hydration": 10}, "structure"))
		ScenePopup.show_scene("empty", def["name"], "You search every corner. Picked clean.", _loot_lines(res2))

# ---------- placeholder visuals ----------

func _part(body, mesh, offset, color, rot = Vector3.ZERO):
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mi.material_override = mat
	mi.position = offset
	mi.rotation_degrees = rot
	body.add_child(mi)
	return mi

func _box(size):
	var b = BoxMesh.new()
	b.size = size
	return b

func _collider(body, size, offset):
	var cs = CollisionShape3D.new()
	var sh = BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = offset
	body.add_child(cs)

func _build(kind, to_player):
	var body = StaticBody3D.new()
	body.rotation.y = atan2(to_player.x, to_player.z)  # local +Z faces the player
	if kind == "cave":
		var dome = SphereMesh.new()
		dome.radius = 1.0
		dome.height = 2.0
		var d = _part(body, dome, Vector3.ZERO, "7a6a58")
		d.scale = Vector3(6.0, 3.5, 6.0)
		_part(body, _box(Vector3(2.6, 2.4, 1.2)), Vector3(0, 1.2, 5.0), "15110e")
		_collider(body, Vector3(9.0, 4.0, 8.0), Vector3(0, 2.0, -0.5))
	elif kind == "house":
		_part(body, _box(Vector3(8.0, 4.0, 6.0)), Vector3(0, 2.0, 0), "a89070")
		_part(body, _box(Vector3(9.0, 0.4, 7.0)), Vector3(0, 4.2, 0), "5a4a3a")
		_part(body, _box(Vector3(1.4, 2.4, 0.3)), Vector3(0, 1.2, 3.05), "1a1410")
		_collider(body, Vector3(8.0, 4.0, 6.0), Vector3(0, 2.0, 0))
	elif kind == "wreck":
		_part(body, _box(Vector3(5.0, 1.8, 2.5)), Vector3(0, 1.0, 0), "6a4a3a", Vector3(0, 0, 8))
		_part(body, _box(Vector3(1.8, 1.4, 2.4)), Vector3(-1.8, 2.2, 0), "4a3a30", Vector3(0, 0, 8))
		_collider(body, Vector3(5.0, 2.4, 2.6), Vector3(0, 1.2, 0))
	else:
		var tent = CylinderMesh.new()
		tent.top_radius = 0.0
		tent.bottom_radius = 2.2
		tent.height = 2.6
		_part(body, tent, Vector3(0, 1.3, 0), "8a7a5a")
		_part(body, _box(Vector3(0.8, 0.3, 0.8)), Vector3(3.0, 0.15, 1.5), "2a1a12")
		_collider(body, Vector3(4.0, 2.6, 4.0), Vector3(0, 1.3, 0))
	# faint light column so it can be seen from far away
	var col = CylinderMesh.new()
	col.top_radius = 0.2
	col.bottom_radius = 0.2
	col.height = 40.0
	var beam = _part(body, col, Vector3(0, 20.0, 0), "ffd890")
	var bm = beam.material_override
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.85, 0.55, 0.18)
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return body
