extends Control

const LOW = 35.0
const CRITICAL = 15.0
const SPACING = 44.0
const ORDER = ["health", "hydration", "hunger", "fatigue", "stamina"]

func _process(_d):
	position = Vector2(20, get_viewport_rect().size.y - 60)
	queue_redraw()

func _draw():
	var x = 0.0
	for stat in ORDER:
		var v = Stats.get(stat)
		if v >= LOW:
			continue
		var col = Color("e0a030")
		if v < CRITICAL:
			var pulse = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 150.0)
			col = Color("d03030").lerp(Color("ff9090"), pulse)
		_icon(stat, Vector2(x, 0), col)
		x += SPACING

func _icon(stat, p, col):
	if stat == "health":
		draw_circle(p + Vector2(10, 12), 7.0, col)
		draw_circle(p + Vector2(22, 12), 7.0, col)
		draw_colored_polygon(PackedVector2Array([p + Vector2(4, 15), p + Vector2(28, 15), p + Vector2(16, 30)]), col)
	elif stat == "hydration":
		draw_circle(p + Vector2(16, 20), 9.0, col)
		draw_colored_polygon(PackedVector2Array([p + Vector2(16, 2), p + Vector2(8, 18), p + Vector2(24, 18)]), col)
	elif stat == "hunger":
		draw_circle(p + Vector2(16, 19), 10.0, col)
		draw_line(p + Vector2(16, 10), p + Vector2(19, 3), col, 2.0)
	elif stat == "fatigue":
		draw_arc(p + Vector2(16, 16), 9.0, deg_to_rad(70), deg_to_rad(290), 24, col, 6.0)
	elif stat == "stamina":
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(18, 2), p + Vector2(8, 18), p + Vector2(15, 18),
			p + Vector2(12, 30), p + Vector2(24, 12), p + Vector2(17, 12)]), col)
