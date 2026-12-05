extends Node

const MAX_SLOTS = 10

var slots = []
var selected = 0
var is_open = false
var panel
var title_label
var list_label
var desc_label

func _ready():
	var layer = CanvasLayer.new()
	layer.layer = 42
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

	title_label = _label(vbox, 20, Color("e8e0d0"), true)
	list_label = _label(vbox, 16, Color("e8e0d0"), false)
	desc_label = _label(vbox, 14, Color("e0b060"), false)
	var hint = _label(vbox, 12, Color("8a8478"), true)
	hint.text = "W / S: select    E or Enter: use    Q: drop one    Tab: close\n1-5 outside the menu: quick use"
	_refresh()

func _label(parent, size, color, center):
	var l = Label.new()
	l.custom_minimum_size = Vector2(400, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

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
	ScenarioManager.message.emit("Dropped %s." % nm)

func _clamp_selection():
	selected = clampi(selected, 0, maxi(slots.size() - 1, 0))

func _open():
	is_open = true
	selected = 0
	panel.position = Vector2(40.0, 90.0)
	panel.visible = true
	Stats.menu_open = true
	_refresh()

func _close():
	is_open = false
	panel.visible = false
	Stats.menu_open = false
	_refresh()

func _refresh():
	if list_label == null:
		return
	title_label.text = "BACKPACK  (%d / %d)" % [slots.size(), MAX_SLOTS]
	var out = ""
	for i in MAX_SLOTS:
		var marker = ">" if (is_open and i == selected) else " "
		if i < slots.size():
			var s = slots[i]
			out += "%s %d.  %s  x%d\n" % [marker, i + 1, Items.ITEMS[s["id"]]["name"], s["count"]]
		else:
			out += "%s %d.  -\n" % [marker, i + 1]
	list_label.text = out
	if selected < slots.size():
		desc_label.text = Items.ITEMS[slots[selected]["id"]]["desc"]
	else:
		desc_label.text = ""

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
			_close()
		elif k == KEY_W or k == KEY_UP:
			selected = maxi(selected - 1, 0)
		elif k == KEY_S or k == KEY_DOWN:
			selected = mini(selected + 1, maxi(slots.size() - 1, 0))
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
