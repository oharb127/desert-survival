extends Node

var leads = []

func add_random_lead():
	var player = get_tree().current_scene.get_node("Player")
	var angle = randf() * TAU
	var dist = randf_range(50.0, 85.0)
	var pos = player.global_position + Vector3(cos(angle), 0, sin(angle)) * dist
	pos.y = 0.5
	var site = _make_site(pos)
	leads.append({"name": "Buried Cache", "position": pos, "node": site})
	print("Lead at ", pos)

func _make_site(pos):
	var mesh = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	mesh.mesh = box
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color("c9a227")
	mesh.material_override = mat
	mesh.set_meta("kind", "cache")
	mesh.set_meta("searched", false)
	mesh.set_meta("discovered", true)
	mesh.add_to_group("searchable")
	get_tree().current_scene.add_child(mesh)
	mesh.global_position = pos
	return mesh

func complete(site_node):
	for l in leads:
		if l["node"] == site_node:
			leads.erase(l)
			break

func nearest(from_pos):
	var best = null
	var best_d = INF
	for l in leads:
		var d = from_pos.distance_to(l["position"])
		if d < best_d:
			best_d = d
			best = l
	return best
