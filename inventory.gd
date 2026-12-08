extends Node
# Backpack, RDR2 style, small, on the left side of the screen.

const MAX_SLOTS = 10
const LIGHT = Color("e8e0d0")
const DARK = Color("1a1612")
const DIM = Color("6a645a")
const TAN = Color("e0c890")

var slots = []
var selected = 0
var is_open = false
var root
var panel
var count_label
var rows = []
var big_icon
var name_label
var desc_label
var effect_label
var _icons = {}

func _ready():
	var layer = CanvasLayer.new()
	layer.layer = 42
	add_child(layer)
	root = Control.new()
	root.visible = false
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = root
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.25)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hbox = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.position = Vector2(24, 70)
	root.add_child(hbox)
	hbox.add_child(_build_list_panel())
	hbox.add_child(_build_detail_panel())
	_refresh()

func _panel_style():
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.04, 0.9)
	sb.border_color = Color("6a5a40")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(12)
	return sb

func _label(parent, size, color, center = false):
	var l = Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _line(parent):
	var r = ColorRect.new()
	r.color = Color(0.88, 0.78, 0.56, 0.35)
	r.custom_minimum_size = Vector2(0, 1)
	parent.add_child(r)

func _build_list_panel():
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style())
	p.custom_minimum_size = Vector2(250, 0)
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	p.add_child(vbox)
	var head = HBoxContainer.new()
	vbox.add_child(head)
	var title = _label(head, 18, TAN)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.text = "BACKPACK"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label = _label(head, 14, DIM)
	count_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_line(vbox)
	for i in MAX_SLOTS:
		var row = PanelContainer.new()
		var st = StyleBoxFlat.new()
		st.set_content_margin_all(3)
		row.add_theme_stylebox_override("panel", st)
		row.custom_minimum_size = Vector2(0, 34)
		var h = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		row.add_child(h)
		var ic = TextureRect.new()
		ic.custom_minimum_size = Vector2(26, 26)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(ic)
		var nm = _label(h, 14, LIGHT)
		nm.autowrap_mode = TextServer.AUTOWRAP_OFF
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var ct = _label(h, 14, LIGHT)
		ct.autowrap_mode = TextServer.AUTOWRAP_OFF
		ct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vbox.add_child(row)
		rows.append({"style": st, "icon": ic, "name": nm, "count": ct})
	return p

func _build_detail_panel():
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style())
	p.custom_minimum_size = Vector2(210, 0)
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	p.add_child(vbox)
	big_icon = TextureRect.new()
	big_icon.custom_minimum_size = Vector2(0, 72)
	big_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vbox.add_child(big_icon)
	name_label = _label(vbox, 16, TAN, true)
	_line(vbox)
	desc_label = _label(vbox, 13, LIGHT)
	desc_label.custom_minimum_size = Vector2(186, 80)
	effect_label = _label(vbox, 13, Color("d8b050"))
	_line(vbox)
	var hint = _label(vbox, 11, DIM, true)
	hint.text = "W/S select   E use   Q drop\nTab close   1-5 quick use"
	return p

func _icon_for(id):
	if _icons.has(id):
		return _icons[id]
	var path = "res://icons/%s.png" % id
	var tex = null
	if ResourceLoader.exists(path):
		tex = load(path)
	_icons[id] = tex
	return tex

func _effect_text(use):
	var parts = PackedStringArray()
	for stat in use:
		if stat == "hours_awake":
			parts.append("%+d h tiredness" % int(use[stat]))
		else:
			parts.append("%+d %s" % [int(use[stat]), stat])
	return ", ".join(parts)

# ---------- items ----------

func give_starting_items():
	slots = []
	add("water_bottle", 1)
	add("canned_food", 1)
	add("bandage", 1)
	add("camp_kit", 1)
	add("firewood", 2)

func count_of(id):
	var n = 0
	for s in slots:
		if s["id"] == id:
			n += int(s["count"])
	return n

func has_item(id, n = 1):
	return count_of(id) >= n

func add(id, n):
	var stack_max = Items.ITEMS[id]["stack"]
	var left = n
	for s in slots:
		if s["id"] == id and s["count"] < stack_max and left > 0:
			var put = mini(stack_max - s["count"], left)
			s["count"] += put
			left -= put
	while left > 0 and slots.size() < MAX_SLOTS:
		var put2 = mini(stack_max, left)
		slots.append({"id": id, "count": put2})
		left -= put2
	_refresh()
	return left

func add_many(list):
	var got = PackedStringArray()
	var lost = PackedStringArray()
	for e in list:
		var left = add(e["id"], e["count"])
		var added = e["count"] - left
		var nm = Items.ITEMS[e["id"]]["name"]
		if added > 0:
			got.append("%s x%d" % [nm, added])
		if left > 0:
			lost.append("%s x%d" % [nm, left])
	if got.size() > 0:
		Sfx.play("pickup")
	return {"got": got, "lost": lost}

func remove(id, n):
	if count_of(id) < n:
		return false
	var left = n
	var i = slots.size() - 1
	while i >= 0 and left > 0:
		var s = slots[i]
		if s["id"] == id:
			var take = mini(int(s["count"]), left)
			s["count"] -= take
			left -= take
			if s["count"] <= 0:
				slots.remove_at(i)
		i -= 1
	_clamp_selection()
	_refresh()
	return true

func take_random(n):
	var taken = PackedStringArray()
	for _i in n:
		if slots.is_empty():
			break
		var idx = randi() % slots.size()
		var s = slots[idx]
		taken.append("%s x%d" % [Items.ITEMS[s["id"]]["name"], s["count"]])
		slots.remove_at(idx)
	_clamp_selection()
	_refresh()
	return taken

func use_slot(i):
	if Stats.sleeping or i < 0 or i >= slots.size():
		return
	var s = slots[i]
	var def = Items.ITEMS[s["id"]]
	var effects = def["use"]
	if effects.is_empty():
		ScenarioManager.message.emit("%s can't be used." % def["name"])
		return
	var parts = PackedStringArray()
	for stat in effects:
		if stat == "hours_awake":
			Stats.hours_awake = max(Stats.hours_awake + effects[stat], 0.0)
			parts.append("%+d h of tiredness" % int(effects[stat]))
		else:
			Stats.change(stat, effects[stat])
			parts.append("%+d %s" % [int(effects[stat]), stat])
	s["count"] -= 1
	if s["count"] <= 0:
		slots.remove_at(i)
	_clamp_selection()
	_refresh()
	Sfx.play("use")
	ScenarioManager.message.emit("Used %s: %s" % [def["name"], ", ".join(parts)])

func _drop_selected():
	if selected >= slots.size():
		return
	var s = slots[selected]
	var nm = Items.ITEMS[s["id"]]["name"]
	s["count"] -= 1
	if s["count"] <= 0:
		slots.remove_at(selected)
	_clamp_selection()
	_refresh()
	Sfx.play("close")
	ScenarioManager.message.emit("Dropped %s." % nm)

func _clamp_selection():
	selected = clampi(selected, 0, maxi(slots.size() - 1, 0))

# ---------- open / close ----------

func _open():
	is_open = true
	selected = 0
	root.visible = true
	Stats.menu_open = true
	Sfx.play("open")
	_refresh()

func _close():
	is_open = false
	root.visible = false
	Stats.menu_open = false
	_refresh()

# ---------- drawing ----------

func _refresh():
	if rows.is_empty():
		return
	count_label.text = "%d / %d" % [slots.size(), MAX_SLOTS]
	for i in MAX_SLOTS:
		var r = rows[i]
		var sel = is_open and i == selected
		var text_color = LIGHT
		if sel:
			r["style"].bg_color = Color(0.9, 0.86, 0.76, 0.95)
			text_color = DARK
		else:
			r["style"].bg_color = Color(0, 0, 0, 0.4)
		if i < slots.size():
			var s = slots[i]
			r["name"].text = Items.ITEMS[s["id"]]["name"]
			r["icon"].texture = _icon_for(s["id"])
			if int(s["count"]) > 1:
				r["count"].text = "x%d" % int(s["count"])
			else:
				r["count"].text = ""
		else:
			r["name"].text = "-"
			r["count"].text = ""
			r["icon"].texture = null
			if not sel:
				text_color = DIM
		r["name"].add_theme_color_override("font_color", text_color)
		r["count"].add_theme_color_override("font_color", text_color)
	if selected < slots.size():
		var def = Items.ITEMS[slots[selected]["id"]]
		big_icon.texture = _icon_for(slots[selected]["id"])
		name_label.text = def["name"].to_upper()
		desc_label.text = def["desc"]
		effect_label.text = _effect_text(def["use"])
	else:
		big_icon.texture = null
		name_label.text = ""
		desc_label.text = ""
		effect_label.text = ""

func _input(event):
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k = event.keycode
	if k == KEY_F7 and Routes.DEBUG:
		for id in Items.ITEMS.keys():
			add(id, 1)
		ScenarioManager.message.emit("Debug: added one of each item.")
		return
	if is_open:
		if k == KEY_TAB or k == KEY_ESCAPE:
			Sfx.play("close")
			_close()
		elif k == KEY_W or k == KEY_UP:
			if selected > 0:
				selected -= 1
				Sfx.play("move")
		elif k == KEY_S or k == KEY_DOWN:
			if selected < slots.size() - 1:
				selected += 1
				Sfx.play("move")
		elif k == KEY_E or k == KEY_ENTER or k == KEY_KP_ENTER:
			use_slot(selected)
		elif k == KEY_Q:
			_drop_selected()
		_refresh()
		get_viewport().set_input_as_handled()
		return
	if Stats.menu_open or Stats.sleeping or Stats.is_dead():
		return
	if k == KEY_TAB:
		_open()
		return
	var idx = k - KEY_1
	if idx >= 0 and idx < 5:
		use_slot(idx)
