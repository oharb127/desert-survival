extends Node
# Full-screen "what just happened" scene with a small animation.
# Use: ScenePopup.show_scene(kind, title, text, lines)
#   kind  = "loot" | "letter" | "rest" | "ambush" | "empty"
#   lines = list of short result lines, e.g. ["Water Bottle x1", "+10 health"]

const ART = Vector2(420, 230)
const LOCK_MS = 900

var layer
var root
var panel
var art
var title_label
var text_label
var loot_label
var hint_label
var is_open = false
var _opened_at = 0
var _type_tween = null

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	root = Control.new()
	root.visible = false
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.05, 0.97)
	sb.border_color = Color("8a7650")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	art = Control.new()
	art.custom_minimum_size = ART
	art.clip_contents = true
	vbox.add_child(art)
	title_label = _label(vbox, 24, Color("e0c890"), true)
	text_label = _label(vbox, 17, Color("e8e0d0"), false)
	loot_label = _label(vbox, 16, Color("d8b050"), false)
	hint_label = _label(vbox, 13, Color("8a8478"), true)
	hint_label.text = "Press E to continue"

func _label(parent, size, color, center):
	var l = Label.new()
	l.custom_minimum_size = Vector2(ART.x, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

# ---------- public ----------

func show_scene(kind, title, text, lines = []):
	_clear_art()
	if kind == "letter":
		Sfx.play("paper")
	elif kind == "loot" or kind == "empty":
		Sfx.play("chest")
	if kind == "letter":
		_art_letter()
	elif kind == "loot":
		_art_chest(true)
	elif kind == "rest":
		_art_rest()
	elif kind == "ambush":
		_art_ambush()
	else:
		_art_chest(false)
	title_label.text = title
	text_label.text = text
	text_label.visible_ratio = 0.0
	loot_label.text = "\n".join(PackedStringArray(lines))
	loot_label.visible = lines.size() > 0
	loot_label.modulate.a = 0.0
	hint_label.modulate.a = 0.0
	is_open = true
	_opened_at = Time.get_ticks_msec()
	Stats.menu_open = true
	root.visible = true
	root.modulate.a = 0.0
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.25)
	if _type_tween != null:
		_type_tween.kill()
	var dur = clampf(text.length() * 0.02, 0.6, 3.0)
	_type_tween = create_tween()
	_type_tween.tween_property(text_label, "visible_ratio", 1.0, dur).set_delay(0.5)
	_type_tween.tween_property(loot_label, "modulate:a", 1.0, 0.3)
	_type_tween.tween_property(hint_label, "modulate:a", 1.0, 0.3)

func close():
	if not is_open:
		return
	is_open = false
	Sfx.play("close")
	root.visible = false
	Stats.menu_open = false
	if _type_tween != null:
		_type_tween.kill()

func _input(event):
	if not is_open:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() - _opened_at < LOCK_MS:
		return
	var k = event.keycode
	if k == KEY_E or k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE or k == KEY_ESCAPE:
		close()

# ---------- placeholder art helpers ----------

func _clear_art():
	for c in art.get_children():
		art.remove_child(c)
		c.queue_free()

func _box(parent, pos, sz, color, radius = 0):
	var p = Panel.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(color)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.position = pos
	p.size = sz
	p.pivot_offset = sz / 2.0
	parent.add_child(p)
	return p

func _poly(points, color, pos = Vector2.ZERO):
	var pg = Polygon2D.new()
	pg.polygon = PackedVector2Array(points)
	pg.color = Color(color)
	pg.position = pos
	art.add_child(pg)
	return pg

func _rise(node, to_y, delay = 0.0):
	var tw = node.create_tween()
	tw.tween_property(node, "position:y", to_y, 0.9).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# ---------- the scenes ----------

func _art_letter():
	_box(art, Vector2.ZERO, ART, "2a2118")
	var paper = _box(art, Vector2(125, 250), Vector2(170, 200), "e6d8b0", 2)
	paper.rotation = 0.12
	var tw = paper.create_tween()
	tw.set_parallel(true)
	tw.tween_property(paper, "position:y", 24.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(paper, "rotation", -0.03, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in 8:
		var w = 130.0
		if i == 7:
			w = 70.0
		var line = _box(paper, Vector2(20, 28 + i * 20), Vector2(w, 4), "6a5a40")
		line.modulate.a = 0.0
		line.create_tween().tween_property(line, "modulate:a", 1.0, 0.2).set_delay(0.9 + i * 0.12)
	var hl = _box(art, Vector2(104, 300), Vector2(38, 56), "c49a78", 10)
	var hr = _box(art, Vector2(278, 300), Vector2(38, 56), "c49a78", 10)
	_rise(hl, 170.0)
	_rise(hr, 170.0)

func _art_chest(treasure):
	_box(art, Vector2.ZERO, ART, "1f1a14")
	_box(art, Vector2(0, 205), Vector2(420, 25), "2e261c")
	_box(art, Vector2(130, 130), Vector2(160, 76), "5a3a22", 6)
	if treasure:
		var glow = _box(art, Vector2(140, 124), Vector2(140, 14), "c9a227", 4)
		glow.modulate.a = 0.0
		glow.create_tween().tween_property(glow, "modulate:a", 1.0, 0.3).set_delay(0.7)
		for i in 6:
			var g = _box(art, Vector2(randf_range(150, 262), randf_range(50, 110)), Vector2(8, 8), "ffe58a", 2)
			g.modulate.a = 0.0
			var gt = g.create_tween()
			gt.tween_property(g, "modulate:a", 1.0, 0.15).set_delay(0.8 + i * 0.15)
			gt.tween_property(g, "modulate:a", 0.0, 0.4)
	var lid = _box(art, Vector2(130, 100), Vector2(160, 34), "7a4e2c", 6)
	lid.pivot_offset = Vector2(0, 34)
	lid.create_tween().tween_property(lid, "rotation", -1.15, 0.5).set_delay(0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var hl = _box(art, Vector2(110, 270), Vector2(36, 56), "c49a78", 10)
	var hr = _box(art, Vector2(274, 270), Vector2(36, 56), "c49a78", 10)
	_rise(hl, 168.0, 0.9)
	_rise(hr, 168.0, 0.9)

func _art_rest():
	_box(art, Vector2.ZERO, ART, "121826")
	var moon = _box(art, Vector2(330, 28), Vector2(42, 42), "dfe6f0", 21)
	moon.modulate.a = 0.0
	moon.create_tween().tween_property(moon, "modulate:a", 1.0, 0.8)
	_box(art, Vector2(0, 190), Vector2(420, 40), "2e261c")
	_poly([Vector2(110, 192), Vector2(200, 84), Vector2(290, 192)], "8a7a5a")
	_poly([Vector2(185, 192), Vector2(200, 140), Vector2(215, 192)], "2a2218")
	var fire = _poly([Vector2(-12, 0), Vector2(0, -34), Vector2(12, 0)], "e8802a", Vector2(335, 192))
	var tw = fire.create_tween()
	tw.set_loops()
	tw.tween_property(fire, "scale", Vector2(1.0, 1.25), 0.25)
	tw.tween_property(fire, "scale", Vector2(1.0, 0.8), 0.25)

func _art_ambush():
	_box(art, Vector2.ZERO, ART, "2a1212")
	_box(art, Vector2(0, 205), Vector2(420, 25), "1a0c0c")
	var head = _box(art, Vector2(430, 50), Vector2(34, 34), "0a0606", 17)
	var body = _box(art, Vector2(430, 88), Vector2(76, 130), "0a0606", 12)
	var t1 = head.create_tween()
	t1.tween_property(head, "position:x", 193.0, 0.25).set_delay(0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var t2 = body.create_tween()
	t2.tween_property(body, "position:x", 172.0, 0.25).set_delay(0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var flash = _box(art, Vector2.ZERO, ART, "c01818")
	flash.modulate.a = 0.0
	var tf = flash.create_tween()
	tf.tween_interval(0.4)
	tf.tween_property(flash, "modulate:a", 1.0 * 0.7, 0.05)
	tf.tween_property(flash, "modulate:a", 0.0, 0.5)
