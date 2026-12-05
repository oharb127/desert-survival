extends Node

const DEBUG = true
const DISTANCE_SCALE = 0.25   # 1.0 = full distances from the design doc
const SEG_MIN = 300.0
const SEG_MAX = 900.0
const WORLD_LIMIT = 1400.0
const MIN_DEST_GAP = 200.0
const MIN_START_GAP = 150.0
const SAVE_PATH = "user://routes.json"

const DIRS = {
	"N": Vector2(0, -1),
	"NE": Vector2(0.7071, -0.7071),
	"E": Vector2(1, 0),
	"SE": Vector2(0.7071, 0.7071),
	"S": Vector2(0, 1),
	"SW": Vector2(-0.7071, 0.7071),
	"W": Vector2(-1, 0),
	"NW": Vector2(-0.7071, -0.7071),
}
const DIR_NAMES = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

const TYPES = {
	"Small Town": {"segs": [4, 6], "color": "d9b45a"},
	"Large City": {"segs": [7, 9], "color": "8fa3b8"},
	"Safe Settlement": {"segs": [5, 7], "color": "6fae6a"},
	"Military Outpost": {"segs": [6, 8], "color": "7a5c3a"},
	"Survivor Community": {"segs": [5, 8], "color": "b86a4a"},
}

var routes = []
var _spawned = false
var _tp_index = 0

func _ready():
	if FileAccess.file_exists(SAVE_PATH):
		var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
		var data = JSON.parse_string(f.get_as_text())
		if data != null and data.has("routes"):
			routes = data["routes"]
			return
	generate_all()

func generate_all():
	routes = []
	var id = 1
	for t in TYPES.keys():
		var r = _generate_route(t)
		if r != null:
			r["id"] = id
			id += 1
			routes.append(r)
		else:
			print("Could not generate a valid route for ", t)
	_save()

func _generate_route(type_name):
	var info = TYPES[type_name]
	for _attempt in 60:
		var n = randi_range(info["segs"][0], info["segs"][1])
		var segs = []
		var points = [[0.0, 0.0]]
		var pos = Vector2.ZERO
		var total = 0.0
		var prev = -1
		var ok = true
		for i in n:
			var di = randi() % 8
			while prev != -1 and (di + 4) % 8 == prev:
				di = randi() % 8
			prev = di
			var dist = snappedf(randf_range(SEG_MIN, SEG_MAX), 50.0) * DISTANCE_SCALE
			pos += DIRS[DIR_NAMES[di]] * dist
			total += dist
			segs.append({"dir": DIR_NAMES[di], "dist": dist})
			points.append([pos.x, pos.y])
			if abs(pos.x) > WORLD_LIMIT or abs(pos.y) > WORLD_LIMIT:
				ok = false
				break
		if ok and pos.length() > MIN_START_GAP and _far_from_others(pos):
			return {
				"destination": type_name,
				"segments": segs,
				"points": points,
				"total": total,
				"danger": snappedf(randf(), 0.1),
			}
	return null

func _far_from_others(pos):
	for r in routes:
		var p = r["points"].back()
		if Vector2(p[0], p[1]).distance_to(pos) < MIN_DEST_GAP:
			return false
	return true

func _save():
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"routes": routes}, "\t"))

func _check(r):
	var pos = Vector2.ZERO
	for s in r["segments"]:
		pos += DIRS[s["dir"]] * s["dist"]
	var last = r["points"].back()
	return pos.distance_to(Vector2(last[0], last[1])) < 1.0

func print_routes():
	for r in routes:
		var last = r["points"].back()
		print("Route ", r["id"], " -> ", r["destination"], " | total ", int(r["total"]), " m | danger ", r["danger"], " | dest (", int(last[0]), ", ", int(last[1]), ") | math ok: ", _check(r))
		for s in r["segments"]:
			print("    ", s["dir"], " ", int(s["dist"]), " m")

func _process(_d):
	if _spawned or not DEBUG:
		return
	var scene = get_tree().current_scene
	if scene == null or not scene.has_node("Player"):
		return
	_spawned = true
	print_routes()
	for r in routes:
		var p = r["points"].back()
		var mesh = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(4, 60, 4)
		mesh.mesh = box
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(TYPES[r["destination"]]["color"])
		mesh.material_override = mat
		scene.add_child(mesh)
		mesh.global_position = Vector3(p[0], 30.0, p[1])

func _input(event):
	if not DEBUG:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var scene = get_tree().current_scene
		if scene == null or not scene.has_node("Player"):
			return
		var player = scene.get_node("Player")
		if event.keycode == KEY_F2 and routes.size() > 0:
			var p = routes[_tp_index % routes.size()]["points"].back()
			_tp_index += 1
			player.global_position = Vector3(p[0], 2.0, p[1] + 25.0)
		elif event.keycode == KEY_F3:
			player.global_position = Vector3(0, 2.0, 0)
