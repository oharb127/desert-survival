extends Node

var panel
var speaker_label
var text_label
var choices_label
var npc = null
var data = null
var stage = "closed"

func _ready():
	var layer = CanvasLayer.new()
	layer.layer = 45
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
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	speaker_label = _label(vbox, 20, Color("e0b060"))
	text_label = _label(vbox, 16, Color("e8e0d0"))
	choices_label = _label(vbox, 15, Color("b8c8e8"))

func _label(parent, size, color):
	var l = Label.new()
	l.custom_minimum_size = Vector2(560, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _process(_d):
	if panel.visible:
		var vp = get_viewport().get_visible_rect().size
		panel.position = Vector2((vp.x - panel.size.x) / 2.0, vp.y - panel.size.y - 40.0)

func _item_name(id):
	return Items.ITEMS[id]["name"]

func _missing(ch):
	for r in ch.get("consume", []):
		if not Inventory.has_item(r["id"], int(r["count"])):
			return _item_name(r["id"])
	return ""

func _choice_text(ch):
	var t = ch["label"]
	var miss = _missing(ch)
	if miss != "":
		t += "   (you don't have: %s)" % miss
	return t

func _show_choices():
	var out = ""
	var choices = data["choices"]
	for i in choices.size():
		out += "%d.  %s\n" % [i + 1, _choice_text(choices[i])]
	out += "%d.  Walk away" % (choices.size() + 1)
	choices_label.text = out

func open(node):
	npc = node
	data = node.get_meta("spawn")["dialogue"]
	stage = "choose"
	speaker_label.text = data["speaker"]
	text_label.text = data["text"]
	_show_choices()
	panel.visible = true
	Stats.menu_open = true

func close():
	panel.visible = false
	Stats.menu_open = false
	stage = "closed"

func _input(event):
	if not panel.visible:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k = event.keycode
	get_viewport().set_input_as_handled()
	if stage == "choose":
		var idx = k - KEY_1
		if idx >= 0 and idx < 9:
			if idx < data["choices"].size():
				_pick(idx)
			elif idx == data["choices"].size():
				close()
		elif k == KEY_ESCAPE:
			close()
	elif stage == "result":
		if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE or k == KEY_E or k == KEY_ESCAPE:
			close()

func _apply_effects(effects):
	var parts = PackedStringArray()
	for stat in effects:
		Stats.change(stat, effects[stat])
		parts.append("%+d %s" % [int(effects[stat]), stat])
	return parts

func _pick(i):
	var ch = data["choices"][i]
	if _missing(ch) != "":
		text_label.text = "You don't have what is needed for that."
		return

	var changes = PackedStringArray()
	for r in ch.get("consume", []):
		Inventory.remove(r["id"], int(r["count"]))
		changes.append("-%d %s" % [int(r["count"]), _item_name(r["id"])])
	var stolen = PackedStringArray()
	if ch.has("steal"):
		stolen = Inventory.take_random(int(ch["steal"]))
	for c in _apply_effects(ch.get("effects", {})):
		changes.append(c)

	var outcomes = ch["outcomes"]
	var total = 0.0
	for o in outcomes:
		total += o["weight"]
	var roll = randf() * total
	var chosen = outcomes[outcomes.size() - 1]
	for o in outcomes:
		if roll < o["weight"]:
			chosen = o
			break
		roll -= o["weight"]

	var text = chosen["text"]
	if ch.has("steal"):
		if stolen.size() > 0:
			text += "\n\nThey take: " + ", ".join(stolen)
		else:
			text += "\n\nYou had nothing they wanted."
	for c2 in _apply_effects(chosen.get("effects", {})):
		changes.append(c2)
	if chosen.has("give"):
		var list = []
		for g in chosen["give"]:
			list.append({"id": g["id"], "count": int(g["count"])})
		var res = Inventory.add_many(list)
		if res["got"].size() > 0:
			text += "\n\nYou receive: " + ", ".join(res["got"])
		if res["lost"].size() > 0:
			text += "\nNo room for: " + ", ".join(res["lost"])
	if chosen.has("clue"):
		var kind = chosen["clue"]
		var clue = Clues.add_random_clue(data["speaker"], "" if kind == "random" else kind)
		if clue != null:
			text += "\n\nNew note in your journal (J):\n" + clue["text"]
	if chosen.get("lead", false):
		Leads.add_random_lead()
		text += "\n\nA map mark was added to your compass."
	if changes.size() > 0:
		text += "\n\n(" + ", ".join(changes) + ")"

	npc.set_meta("searched", true)
	stage = "result"
	text_label.text = text
	choices_label.text = "Press Enter to continue"
