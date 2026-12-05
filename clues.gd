extends Node

signal clue_added(clue)

const DIR_WORDS = {
	"N": "north", "NE": "north-east", "E": "east", "SE": "south-east",
	"S": "south", "SW": "south-west", "W": "west", "NW": "north-west",
}
const DIR_NAMES = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const KIND_WEIGHTS = {"full": 0.07, "legs": 0.30, "direction": 0.30, "warning": 0.18, "inaccurate": 0.15}

var known = []
var panel
var list_label

func _ready():
	var layer = CanvasLayer.new()
	add_child(layer)
	panel = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.08, 0.93)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	panel.visible = false
	layer.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title = Label.new()
	title.text = "JOURNAL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("e8e0d0"))
	vbox.add_child(title)

	list_label = Label.new()
	list_label.custom_minimum_size = Vector2(420, 0)
	list_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list_label.add_theme_font_size_override("font_size", 14)
	list_label.add_theme_color_override("font_color", Color("e8e0d0"))
	vbox.add_child(list_label)

	var hint = Label.new()
	hint.text = "Press J to close"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("8a8478"))
	vbox.add_child(hint)
	_refresh()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_J:
			panel.visible = not panel.visible
			_refresh()
		elif event.keycode == KEY_F4 and Routes.DEBUG:
			add_random_clue("Debug")

func _process(_d):
	if panel.visible:
		var vp = get_viewport().get_visible_rect().size
		panel.position = Vector2((vp.x - panel.size.x) / 2.0, 70.0)

func _refresh():
	if known.is_empty():
		list_label.text = "No clues yet. Search houses, boxes and bodies."
		return
	var out = ""
	for i in known.size():
		var c = known[i]
		out += "%d. %s\n    (found: %s)\n\n" % [i + 1, c["text"], c["source"]]
	list_label.text = out

func add_random_clue(source, forced_kind = ""):
	if Routes.routes.is_empty():
		return null
	var clue = null
	for _i in 8:
		var c = _make_clue(forced_kind)
		if not _is_known(c["text"]):
			clue = c
			break
	if clue == null:
		return null
	clue["source"] = source
	known.append(clue)
	_refresh()
	clue_added.emit(clue)
	print("Clue (", clue["kind"], ", accurate: ", clue["accurate"], ", route ", clue["route_id"], "): ", clue["text"])
	return clue

func _is_known(text):
	for k in known:
		if k["text"] == text:
			return true
	return false

func _pick_kind():
	var roll = randf()
	for k in KIND_WEIGHTS:
		if roll < KIND_WEIGHTS[k]:
			return k
		roll -= KIND_WEIGHTS[k]
	return "legs"

func _round25(d):
	return maxi(int(round(d / 25.0)) * 25, 25)

func _leg_text(seg):
	return "%s about %d m" % [DIR_WORDS[seg["dir"]], _round25(seg["dist"])]

func _make_clue(forced_kind = ""):
	var r = Routes.routes[randi() % Routes.routes.size()]
	var kind = forced_kind if forced_kind != "" else _pick_kind()
	var segs = r["segments"]
	var dest = r["destination"]
	var n = segs.size()
	var text = ""
	var accurate = true

	if kind == "full":
		var parts = PackedStringArray()
		for s in segs:
			parts.append(_leg_text(s))
		text = "A complete route to the %s, drawn in pencil: %s." % [dest, ", then ".join(parts)]
	elif kind == "legs":
		var i = randi() % (n - 1)
		text = "Torn letter: on the way to the %s, leg %d goes %s, then leg %d goes %s." % [dest, i + 1, _leg_text(segs[i]), i + 2, _leg_text(segs[i + 1])]
	elif kind == "direction":
		var i = randi() % n
		if i == 0:
			text = "Scribbled note: the way to the %s begins by heading %s from the crash site." % [dest, DIR_WORDS[segs[0]["dir"]]]
		else:
			text = "Scribbled note: leg %d of the way to the %s heads %s." % [i + 1, dest, DIR_WORDS[segs[i]["dir"]]]
	elif kind == "warning":
		var d = r["danger"]
		var how = "mostly quiet, travelers say"
		if d >= 0.7:
			how = "extremely dangerous. Bandits have been seen along it"
		elif d >= 0.4:
			how = "risky. Some travelers never came back"
		text = "Warning on a note: the road to the %s is %s." % [dest, how]
	else:
		accurate = false
		var i = randi() % (n - 1)
		var a = segs[i].duplicate()
		if randf() < 0.5:
			var idx = DIR_NAMES.find(a["dir"])
			a["dir"] = DIR_NAMES[(idx + randi_range(2, 6)) % 8]
		else:
			a["dist"] = a["dist"] * 1.6
		text = "Smeared note: on the way to the %s, leg %d goes %s, then leg %d goes %s." % [dest, i + 1, _leg_text(a), i + 2, _leg_text(segs[i + 1])]

	return {"text": text, "route_id": r["id"], "kind": kind, "accurate": accurate}
