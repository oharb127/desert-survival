extends CanvasLayer

const STATS = ["health", "hydration", "hunger", "fatigue", "stamina", "focus"]
var panel
var rows = {}
var awake_label

func _ready():
	panel = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.03, 0.85)
	style.border_color = Color("6a5a40")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(170, 0)
	panel.position = Vector2(16, 56)
	panel.visible = false
	add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var title = Label.new()
	title.text = "SURVIVAL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("e0c890"))
	vbox.add_child(title)

	var compass = Control.new()
	compass.set_script(load("res://compass.gd"))
	compass.custom_minimum_size = Vector2(90, 88)
	compass.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(compass)

	for stat in STATS:
		var row = PanelContainer.new()
		var rstyle = StyleBoxFlat.new()
		rstyle.bg_color = Color(0.9, 0.85, 0.7, 0.07)
		rstyle.set_border_width_all(2)
		rstyle.border_color = Color(0, 0, 0, 0)
		rstyle.set_content_margin_all(3)
		row.add_theme_stylebox_override("panel", rstyle)
		var h = HBoxContainer.new()
		var name_label = Label.new()
		name_label.text = stat.capitalize()
		name_label.add_theme_font_size_override("font_size", 13)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value_label = Label.new()
		value_label.add_theme_font_size_override("font_size", 13)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(name_label)
		h.add_child(value_label)
		row.add_child(h)
		vbox.add_child(row)
		rows[stat] = {"style": rstyle, "value": value_label}

	awake_label = Label.new()
	awake_label.add_theme_font_size_override("font_size", 12)
	awake_label.add_theme_color_override("font_color", Color("8a8478"))
	awake_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(awake_label)

	var icons = Control.new()
	icons.set_script(load("res://status_icons.gd"))
	add_child(icons)

func _input(event):
	if event is InputEventKey and event.keycode == KEY_ALT and event.location == KEY_LOCATION_LEFT:
		if event.pressed and not panel.visible:
			Sfx.play("open")
		elif not event.pressed and panel.visible:
			Sfx.play("close")
		panel.visible = event.pressed

func _process(_d):
	if not panel.visible:
		return
	var lowest = "health"
	for stat in STATS:
		var v = Stats.get(stat)
		rows[stat]["value"].text = str(int(round(v)))
		rows[stat]["style"].border_color = Color(0, 0, 0, 0)
		if stat != "stamina" and stat != "focus" and v < Stats.get(lowest):
			lowest = stat
	if Stats.get(lowest) < 50.0:
		rows[lowest]["style"].border_color = Color("a83232")
	awake_label.text = "Awake for %d h" % int(Stats.hours_awake)
