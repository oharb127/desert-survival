extends Node

const SAVE_PATH = "user://save.json"
const AUTOSAVE_SECONDS = 60.0

var _started = false
var _was_sleeping = false
var _timer = 0.0
var _wiping = false

func _process(delta):
	var scene = get_tree().current_scene
	if scene == null or not scene.has_node("Player"):
		return
	if not _started:
		_started = true
		if FileAccess.file_exists(SAVE_PATH):
			load_game()
		else:
			Inventory.give_starting_items()
			save_game()
		Clock.new_day.connect(_autosave_day)
		_was_sleeping = Stats.sleeping
		return
	if _was_sleeping and not Stats.sleeping:
		_autosave()
	_was_sleeping = Stats.sleeping
	_timer += delta
	if _timer >= AUTOSAVE_SECONDS:
		_timer = 0.0
		_autosave()

func _autosave_day(_day):
	_autosave()

func _autosave():
	if Stats.sleeping or Stats.menu_open:
		return
	save_game()

func _input(event):
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_F10:
		save_game(false)
	elif event.keycode == KEY_F11:
		load_game()
	elif event.keycode == KEY_F12 and Routes.DEBUG:
		_new_game()

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _wiping:
		_autosave()

func _new_game():
	_wiping = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Routes.SAVE_PATH))
	print("New game: save and routes deleted. Run the game again.")
	get_tree().quit()

func _find_scenario(id):
	for s in ScenarioManager.scenarios:
		if s["id"] == id:
			return s
	return null

func _gather():
	var player = get_tree().current_scene.get_node("Player")
	var pp = player.global_position
	var enc = []
	for node in get_tree().get_nodes_in_group("searchable"):
		if node.get_meta("kind", "structure") == "cache":
			continue
		var p = node.global_position
		enc.append({
			"id": node.get_meta("scenario")["id"],
			"pos": [p.x, p.y, p.z],
			"searched": node.get_meta("searched"),
			"discovered": node.get_meta("discovered"),
		})
	var leads = []
	for l in Leads.leads:
		var lp = l["position"]
		leads.append([lp.x, lp.y, lp.z])
	return {
		"version": 1,
		"clock": {"day": Clock.day, "time": Clock.time_of_day},
		"stats": {
			"health": Stats.health,
			"hydration": Stats.hydration,
			"hunger": Stats.hunger,
			"stamina": Stats.stamina,
			"hours_awake": Stats.hours_awake,
		},
		"player": {
			"pos": [pp.x, pp.y, pp.z],
			"yaw": player.rotation.y,
			"pitch": player.get_node("Head").rotation.x,
		},
		"scenario": {
			"fired_unique": ScenarioManager.fired_unique,
			"last_fired_day": ScenarioManager.last_fired_day,
			"total_traveled": ScenarioManager.total_traveled,
			"traveled": ScenarioManager.traveled,
			"next_check": ScenarioManager.next_check,
		},
		"clues": Clues.known,
		"leads": leads,
		"encounters": enc,
		"inventory": Inventory.slots,
		"camp": Camp.to_dict(),
	}

func save_game(silent = true):
	if Stats.is_dead():
		return
	var scene = get_tree().current_scene
	if scene == null or not scene.has_node("Player"):
		return
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(_gather(), "\t"))
	f.close()
	print("Game saved")
	if not silent:
		ScenarioManager.message.emit("Game saved.")

func load_game():
	if not FileAccess.file_exists(SAVE_PATH):
		print("No save file")
		return false
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if d == null or typeof(d) != TYPE_DICTIONARY:
		print("Save file is damaged")
		return false
	var scene = get_tree().current_scene
	var player = scene.get_node("Player")

	Stats.wake_up()
	SleepUI._close()
	Inventory._close()
	Dialogue.close()
	Clock.day = int(d["clock"]["day"])
	Clock.time_of_day = float(d["clock"]["time"])
	var st = d["stats"]
	Stats.health = float(st["health"])
	Stats.hydration = float(st["hydration"])
	Stats.hunger = float(st["hunger"])
	Stats.stamina = float(st["stamina"])
	Stats.hours_awake = float(st["hours_awake"])

	var p = d["player"]
	player.global_position = Vector3(p["pos"][0], p["pos"][1], p["pos"][2])
	player.rotation.y = float(p["yaw"])
	player.get_node("Head").rotation.x = float(p["pitch"])
	player.velocity = Vector3.ZERO

	var sc = d["scenario"]
	ScenarioManager.fired_unique = sc["fired_unique"]
	ScenarioManager.last_fired_day = sc["last_fired_day"]
	ScenarioManager.total_traveled = float(sc["total_traveled"])
	ScenarioManager.traveled = float(sc["traveled"])
	ScenarioManager.next_check = float(sc["next_check"])

	Clues.known = d["clues"]
	Clues._refresh()

	for l in Leads.leads:
		if is_instance_valid(l["node"]):
			l["node"].queue_free()
	Leads.leads = []
	for lp in d["leads"]:
		var pos = Vector3(lp[0], lp[1], lp[2])
		var site = Leads._make_site(pos)
		Leads.leads.append({"name": "Buried Cache", "position": pos, "node": site})

	for node in get_tree().get_nodes_in_group("searchable"):
		if node.get_meta("kind", "structure") != "cache":
			node.queue_free()
	for e in d["encounters"]:
		var s = _find_scenario(e["id"])
		if s == null or not s.has("spawn"):
			continue
		var epos = Vector3(e["pos"][0], e["pos"][1], e["pos"][2])
		var body = scene.build_encounter(s, epos)
		body.set_meta("searched", e["searched"])
		body.set_meta("discovered", e["discovered"])

	if d.has("inventory"):
		Inventory.slots = d["inventory"]
		for slot in Inventory.slots:
			slot["count"] = int(slot["count"])
		Inventory._refresh()
	else:
		Inventory.give_starting_items()
	Camp.from_dict(d.get("camp", {}))
	print("Game loaded")
	ScenarioManager.message.emit("Game loaded.")
	return true
	
func new_game():
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Routes.SAVE_PATH))
	Stats.wake_up()
	SleepUI._close()
	Inventory._close()
	Dialogue.close()
	ScenarioManager.set_process(false)
	get_tree().reload_current_scene()
	await get_tree().process_frame
	await get_tree().process_frame

	Clock.day = 1
	Clock.time_of_day = 8.0
	Clock.time_scale = 1.0
	Clock._last_hour = 8
	Stats.revive()
	Stats.health = 100.0
	Stats.hydration = 100.0
	Stats.hunger = 100.0
	Stats.fatigue = 100.0
	Stats.stamina = 100.0
	Stats.focus = 100.0
	Stats.hours_awake = 0.0
	Stats.sprinting = false
	ScenarioManager.fired_unique = []
	ScenarioManager.last_fired_day = {}
	ScenarioManager.traveled = 0.0
	ScenarioManager.total_traveled = 0.0
	ScenarioManager.next_check = randf_range(ScenarioManager.ENCOUNTER_DISTANCE_MIN, ScenarioManager.ENCOUNTER_DISTANCE_MAX)
	ScenarioManager.player = null
	ScenarioManager.set_process(true)
	Leads.leads = []
	Routes.routes = []
	Routes.generate_all()
	Routes._spawned = false
	Routes._tp_index = 0
	Clues.known = []
	Clues._refresh()
	Inventory.selected = 0
	Inventory.give_starting_items()
	Camp.tent = null
	Camp.fire = null
	Camp.fire_light = null
	Camp.fire_flame = null
	Camp.fire_until = -1.0
	Perception.stability = 100.0
	Perception._spike = 0.0
	Monsters.stalker = null
	Monsters.phantoms = []
	Monsters._check_timer = 0.0
	Monsters._cooldown = 20.0
	Monsters._phantom_timer = 8.0
	Monsters._sprint_memory = 0.0
	Painter._styled = false
	if Audio.fire_player != null and is_instance_valid(Audio.fire_player):
		Audio.fire_player.queue_free()
	Audio.fire_player = null
	Audio._stalker_seen = null
	Audio._growl_player = null
	Audio._phantoms_seen.clear()
	GameFlow._dest_spawned = false
	GameFlow._ended = false
	_was_sleeping = false
	_timer = 0.0
	save_game()
	ScenarioManager.message.emit("A new journey begins.")
