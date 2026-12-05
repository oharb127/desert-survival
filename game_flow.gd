extends Node

const ARRIVE_RADIUS = 14.0
const CITY_ARRIVE_RADIUS = 24.0

var layer
var root
var box
var _screen = "main"
var _prev_screen = "main"
var _menu_open = false
var _dest_spawned = false
var _ended = false
var _status = null
var _volume = 100.0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	root = Control.new()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.08, 0.96)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size = Vector2(340, 0)
	panel.add_child(box)
	_show_main()

# ---------- menu building blocks ----------

func _label(text, size, color):
	var l = Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(340, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	box.add_child(l)
	return l

func _button(text, callable, disabled = false):
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 42)
	b.disabled = disabled
	b.pressed.connect(callable)
	box.add_child(b)
	return b

func _begin_panel(title_text, subtitle = ""):
	_menu_open = true
	get_tree().paused = true
	root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	_status = null
	_label(title_text, 34, Color("e8e0d0"))
	if subtitle != "":
		_label(subtitle, 15, Color("b8b0a0"))

func _close_menu():
	_screen = ""
	_menu_open = false
	root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------- screens ----------

func _show_main():
	_screen = "main"
	_begin_panel("DESERT SURVIVAL", "Demo - working title")
	_button("Continue", _on_continue, not FileAccess.file_exists("user://save.json"))
	_button("New Game", _on_new_game)
	_button("Settings", _on_settings)
	_button("Quit", _on_quit)

func _show_pause():
	_screen = "pause"
	_begin_panel("PAUSED")
	_button("Resume", _resume)
	_button("Save Game", _on_save)
	_button("Settings", _on_settings)
	_button("Main Menu", _on_main_menu)
	_button("Quit", _on_quit)
	_status = _label("", 14, Color("b8d8b8"))

func _on_settings():
	_prev_screen = _screen
	_screen = "settings"
	_begin_panel("SETTINGS")
	_label("Volume", 16, Color("b8b0a0"))
	var slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = _volume
	slider.custom_minimum_size = Vector2(300, 24)
	slider.value_changed.connect(_on_volume)
	box.add_child(slider)
	var paint = CheckBox.new()
	paint.text = "Painterly look"
	paint.button_pressed = Painter.enabled
	paint.toggled.connect(_on_painterly)
	box.add_child(paint)
	var full = CheckBox.new()
	full.text = "Fullscreen"
	full.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	full.toggled.connect(_on_fullscreen)
	box.add_child(full)
	_button("Back", _on_back)

func _show_ending(r):
	_ended = true
	_screen = "ending"
	_begin_panel("YOU MADE IT", "You reached the %s." % r["destination"])
	var info = "Days survived: %d\nDistance walked: %d m\nClues found: %d\nRoute %d: %d m, danger %.1f" % [Clock.day, int(ScenarioManager.total_traveled), Clues.known.size(), int(r["id"]), int(r["total"]), r["danger"]]
	_label(info, 16, Color("e8e0d0"))
	_button("Keep exploring", _resume)
	_button("New Game", _on_new_game)
	_button("Main Menu", _on_main_menu)
	_button("Quit", _on_quit)

# ---------- button actions ----------

func _resume():
	_close_menu()

func _on_continue():
	var started = SaveGame._started
	_close_menu()
	if started:
		SaveGame.load_game()

func _on_new_game():
	_close_menu()
	SaveGame.new_game()

func _on_save():
	SaveGame.save_game(false)
	if _status != null:
		_status.text = "Game saved."

func _on_main_menu():
	SaveGame.save_game()
	_show_main()

func _on_quit():
	get_tree().quit()

func _on_back():
	if _prev_screen == "pause":
		_show_pause()
	else:
		_show_main()

func _on_volume(v):
	_volume = v
	if v <= 0.0:
		AudioServer.set_bus_mute(0, true)
	else:
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, linear_to_db(v / 100.0))

func _on_painterly(on):
	Painter.enabled = on
	Painter.rect.visible = on

func _on_fullscreen(on):
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

# ---------- input and per-frame ----------

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _screen == "pause":
			_resume()
		elif _screen == "settings":
			_on_back()
		elif _screen == "" and not Stats.menu_open and not Stats.is_dead():
			_show_pause()
	elif event is InputEventMouseButton and event.pressed and _screen == "" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(_d):
	if _menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	var scene = get_tree().current_scene
	if scene == null or not scene.has_node("Player"):
		return
	var player = scene.get_node("Player")
	if not _dest_spawned:
		_dest_spawned = true
		_build_destinations(scene)
	if _ended or Stats.is_dead():
		return
	for r in Routes.routes:
		var p = r["points"].back()
		var d = Vector2(player.global_position.x - p[0], player.global_position.z - p[1]).length()
		var rad = ARRIVE_RADIUS
		if r["destination"] == "Large City":
			rad = CITY_ARRIVE_RADIUS
		if d < rad:
			_show_ending(r)
			return

# ---------- destinations ----------

func _build_destinations(scene):
	for r in Routes.routes:
		var p = r["points"].back()
		var kind = r["destination"]
		var count = 5
		var ring = 10.0
		var col = Color("a89070")
		if kind == "Large City":
			count = 9
			ring = 20.0
			col = Color("8a96a8")
		elif kind == "Military Outpost":
			count = 5
			col = Color("6a6a50")
		elif kind == "Survivor Community":
			count = 6
			col = Color("8a6a50")
		elif kind == "Safe Settlement":
			count = 6
			col = Color("7a9a7a")
		var holder = Node3D.new()
		for i in count:
			var a = float(i) / float(count) * TAU
			var h = 3.0 + float((i * 7) % 4)
			var body = StaticBody3D.new()
			var mesh = MeshInstance3D.new()
			var bm = BoxMesh.new()
			bm.size = Vector3(6.0, h, 6.0)
			mesh.mesh = bm
			var mat = StandardMaterial3D.new()
			mat.albedo_color = col.darkened(0.1 * float(i % 3))
			mesh.material_override = mat
			var cs = CollisionShape3D.new()
			var shape = BoxShape3D.new()
			shape.size = Vector3(6.0, h, 6.0)
			cs.shape = shape
			body.add_child(mesh)
			body.add_child(cs)
			body.position = Vector3(cos(a) * ring, h / 2.0, sin(a) * ring)
			holder.add_child(body)
		scene.add_child(holder)
		holder.global_position = Vector3(p[0], 0.0, p[1])
