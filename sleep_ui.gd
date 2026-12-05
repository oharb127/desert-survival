extends Node

const MAX_HOURS = 12

var hours = 6
var panel
var clock
var wake_label
var info_label
var warn_label

func _ready():
	var layer = CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	panel = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.08, 0.95)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.visible = false
	layer.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title = _label(vbox, 20, Color("e8e0d0"), true)
	title.text = "REST"

	clock = Control.new()
	clock.custom_minimum_size = Vector2(160, 160)
	clock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	clock.draw.connect(_draw_clock)
	vbox.add_child(clock)

	wake_label = _label(vbox, 17, Color("e8e0d0"), true)
	info_label = _label(vbox, 14, Color("e8e0d0"), false)
	warn_label = _label(vbox, 13, Color("e0a030"), false)
	var hint = _label(vbox, 12, Color("8a8478"), true)
	hint.text = "A / D or arrows: change hours     Enter: sleep     Z: cancel"

func _label(parent, size, color, center):
	var l = Label.new()
	l.custom_minimum_size = Vector2(380, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _open():
	panel.visible = true
	Stats.menu_open = true

func _close():
	panel.visible = false
	Stats.menu_open = false

func _input(event):
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k = event.keycode
	if k == KEY_Z:
		if Stats.sleeping:
			Stats.wake_up()
		elif panel.visible:
			_close()
		elif not Stats.is_dead() and not Stats.menu_open:
			_open()
	elif panel.visible:
		if k == KEY_LEFT or k == KEY_A:
			hours = maxi(hours - 1, 1)
		elif k == KEY_RIGHT or k == KEY_D:
			hours = mini(hours + 1, MAX_HOURS)
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			_close()
			Stats.start_sleep(hours)

func _process(_d):
	if not panel.visible:
		return
	var vp = get_viewport().get_visible_rect().size
	panel.position = Vector2((vp.x - panel.size.x) / 2.0, (vp.y - panel.size.y) / 2.0)
	_refresh()
	clock.queue_redraw()

func _refresh():
	var p = Stats.predict_sleep(hours)
	var wake = fposmod(Clock.time_of_day + hours, 24.0)
	wake_label.text = "Sleep %d h  (wake up at %02d:%02d)" % [hours, int(wake), int((wake - int(wake)) * 60.0)]
	info_label.text = "Fatigue    %d  ->  %d\nStamina    %d  ->  %d\nHunger     %d  ->  %d\nHydration  %d  ->  %d\nHealth     %d  ->  %d" % [
		round(Stats.fatigue), round(p["fatigue"]),
		round(Stats.stamina), round(p["stamina"]),
		round(Stats.hunger), round(p["hunger"]),
		round(Stats.hydration), round(p["hydration"]),
		round(Stats.health), round(p["health"]),
	]
	var w = ""
	if Camp.near_tent():
		w += "Sleeping in your tent. You will rest better.\n"
	else:
		w += "Sleeping in the open. You will rest worse.\n"
	if Stats.hours_awake <= 0.5:
		w += "You are not tired.\n"
	else:
		var need = int(ceil(Stats.hours_awake / (Stats.SLEEP_RECOVERY * Camp.sleep_quality())))
		if hours > need:
			w += "You'd be fully rested after %d h. Extra hours only cost food and water.\n" % need
	if p["hunger"] <= 0.0:
		w += "You will starve while sleeping!\n"
	elif p["hunger"] < 25.0:
		w += "You will wake up hungry.\n"
	if p["hydration"] <= 0.0:
		w += "You will die of thirst while sleeping!\n"
	elif p["hydration"] < 25.0:
		w += "You will wake up thirsty.\n"
	if p["health"] < Stats.health:
		w += "You will lose health.\n"
	warn_label.text = w

func _draw_clock():
	var font = ThemeDB.fallback_font
	var c = Vector2(80, 80)
	var r = 74.0
	clock.draw_circle(c, r, Color(0.14, 0.14, 0.14, 1))
	clock.draw_arc(c, r, 0, TAU, 64, Color("b8b0a0"), 2.0)
	var cur = fposmod(Clock.time_of_day, 12.0) / 12.0 * TAU - PI / 2.0
	var sweep = float(hours) / 12.0 * TAU
	clock.draw_arc(c, r - 26.0, cur, cur + sweep, 64, Color("4f7fc4"), 8.0)
	for i in 12:
		var a = i / 12.0 * TAU - PI / 2.0
		var d = Vector2(cos(a), sin(a))
		var inner = r - (14.0 if i % 3 == 0 else 8.0)
		clock.draw_line(c + d * (r - 2.0), c + d * inner, Color("b8b0a0"), 2.0)
	var labels = {0: "12", 3: "3", 6: "6", 9: "9"}
	for i in labels:
		var a = i / 12.0 * TAU - PI / 2.0
		var pos = c + Vector2(cos(a), sin(a)) * (r - 24.0)
		clock.draw_string(font, pos + Vector2(-10, 5), labels[i], HORIZONTAL_ALIGNMENT_CENTER, 20, 13, Color("e8e0d0"))
	var wake_a = cur + sweep
	clock.draw_line(c, c + Vector2(cos(wake_a), sin(wake_a)) * (r - 34.0), Color("8fb4ee"), 2.0)
	clock.draw_line(c, c + Vector2(cos(cur), sin(cur)) * (r - 30.0), Color("e8e0d0"), 3.0)
	clock.draw_circle(c, 4.0, Color("e8e0d0"))
