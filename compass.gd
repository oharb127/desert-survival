extends Control

var player = null

func _process(_d):
	queue_redraw()

func _draw():
	if player == null:
		player = get_tree().current_scene.get_node("Player")
	var font = ThemeDB.fallback_font
	var r = 30.0
	var c = Vector2(size.x / 2.0, r + 4.0)
	draw_circle(c, r, Color(0, 0, 0, 0.5))
	draw_arc(c, r, 0, TAU, 48, Color("b8b0a0"), 1.5)

	var inv = player.global_transform.affine_inverse()
	var n_local = player.global_transform.basis.inverse() * Vector3(0, 0, -1)
	var na = atan2(n_local.x, -n_local.z)
	var np = c + Vector2(sin(na), -cos(na)) * (r - 8.0)
	draw_string(font, np + Vector2(-5, 4), "N", HORIZONTAL_ALIGNMENT_CENTER, 10, 11, Color("e8e0d0"))

	var text_y = c.y + r + 14.0
	var lead = Leads.nearest(player.global_position)
	if lead == null:
		draw_string(font, Vector2(0, text_y), "No leads", HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color("8a8478"))
		return
	var local = inv * lead["position"]
	var a = atan2(local.x, -local.z)
	var tip = c + Vector2(sin(a), -cos(a)) * (r - 6.0)
	draw_line(c, tip, Color("c0392b"), 2.0)
	draw_circle(c, 3.0, Color("e8e0d0"))
	var dist = player.global_position.distance_to(lead["position"])
	draw_string(font, Vector2(0, text_y), "%d m" % int(dist), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color("e8e0d0"))
