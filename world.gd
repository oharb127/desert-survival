extends Node3D

@onready var player = $Player

func _ready():
	ScenarioManager.scenario_triggered.connect(_on_scenario)

func _on_scenario(s, _outcome):
	if not s.has("spawn"):
		return
	_spawn(s)

func _spawn(s):
	var sp = s["spawn"]
	var size = Vector3(sp["size"][0], sp["size"][1], sp["size"][2])
	var forward = -player.global_transform.basis.z
	forward.y = 0
	forward = forward.normalized().rotated(Vector3.UP, randf_range(-1.0, 1.0))
	var pos = player.global_position + forward * sp.get("distance", 60.0)
	pos.y = size.y / 2.0
	build_encounter(s, pos)
	print("Spawned ", s["name"], " at ", pos, " (", int(player.global_position.distance_to(pos)), " m away)")

func build_encounter(s, pos):
	var sp = s["spawn"]
	var kind = sp["kind"]
	var size = Vector3(sp["size"][0], sp["size"][1], sp["size"][2])
	var body = StaticBody3D.new()
	var mesh = MeshInstance3D.new()
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(sp["color"])

	if kind == "person":
		var cap = CapsuleMesh.new()
		cap.radius = size.x / 2.0
		cap.height = size.y
		mesh.mesh = cap
		var col = CollisionShape3D.new()
		var cshape = CapsuleShape3D.new()
		cshape.radius = size.x / 2.0
		cshape.height = size.y
		col.shape = cshape
		body.add_child(col)
	elif kind == "body":
		var lying = CapsuleMesh.new()
		lying.radius = 0.3
		lying.height = 1.7
		mesh.mesh = lying
		mesh.rotation_degrees = Vector3(0, 0, 90)
		pos.y = 0.3
		body.rotation.y = randf() * TAU
	else:
		var box = BoxMesh.new()
		box.size = size
		mesh.mesh = box
		var col2 = CollisionShape3D.new()
		var shape = BoxShape3D.new()
		shape.size = size
		col2.shape = shape
		body.add_child(col2)

	mesh.material_override = mat
	body.add_child(mesh)

	if Routes.DEBUG:
		var beacon = MeshInstance3D.new()
		var bm = BoxMesh.new()
		bm.size = Vector3(0.25, 12.0, 0.25)
		beacon.mesh = bm
		var bmat = StandardMaterial3D.new()
		bmat.albedo_color = Color("ff40ff")
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beacon.material_override = bmat
		beacon.position = Vector3(0, 6.0, 0)
		body.add_child(beacon)

	body.set_meta("scenario", s)
	body.set_meta("spawn", sp)
	body.set_meta("searched", false)
	body.set_meta("discovered", false)
	body.add_to_group("searchable")
	add_child(body)
	body.global_position = pos
	return body

func _process(_d):
	for node in get_tree().get_nodes_in_group("searchable"):
		if node.get_meta("discovered"):
			continue
		if player.global_position.distance_to(node.global_position) < 25.0:
			node.set_meta("discovered", true)
			var s = node.get_meta("scenario")
			var sp = node.get_meta("spawn")
			ScenarioManager.message.emit("%s\nWalk up to it and press E." % sp.get("found_text", "You found: " + s["name"]))
