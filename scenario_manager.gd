extends Node

signal scenario_triggered(scenario, outcome)
signal message(text)

const ENCOUNTER_DISTANCE_MIN = 60.0   # real game: 300
const ENCOUNTER_DISTANCE_MAX = 100.0  # real game: 500
const ENCOUNTER_CHANCE = 0.6
const MINOR_FIND_CHANCE = 0.3

var scenarios = []
var fired_unique = []
var last_fired_day = {}
var player = null
var last_pos = Vector3.ZERO
var traveled = 0.0
var next_check = 80.0
var total_traveled = 0.0

func _ready():
	for path in ["res://scenarios.json", "res://people_scenarios.json"]:
		var file = FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var data = JSON.parse_string(file.get_as_text())
		if data != null:
			scenarios.append_array(data["scenarios"])
	next_check = randf_range(ENCOUNTER_DISTANCE_MIN, ENCOUNTER_DISTANCE_MAX)

func _input(event):
	if Routes.DEBUG and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		_encounter_check()

func _process(_d):
	if player == null:
		var scene = get_tree().current_scene
		if scene == null or not scene.has_node("Player"):
			return
		player = scene.get_node("Player")
		last_pos = player.global_position
		return
	var p = player.global_position
	var step = Vector2(p.x - last_pos.x, p.z - last_pos.z).length()
	last_pos = p
	if step > 10.0:
		return
	traveled += step
	total_traveled += step
	if traveled >= next_check:
		traveled = 0.0
		next_check = randf_range(ENCOUNTER_DISTANCE_MIN, ENCOUNTER_DISTANCE_MAX)
		_encounter_check()

func _is_eligible(s, day, want_minor):
	if s.get("minor", false) != want_minor:
		return false
	if s["id"] == "sleeping_camp_theft":
		return false
	var dr = s["day_range"]
	if day < dr["min"]:
		return false
	if dr["max"] != null and day > dr["max"]:
		return false
	var pc = s["player_count_range"]
	if 1 < pc["min"] or 1 > pc["max"]:
		return false
	if s["unique_or_repeatable"] == "unique" and s["id"] in fired_unique:
		return false
	if last_fired_day.has(s["id"]) and day - last_fired_day[s["id"]] < s["cooldown_days"]:
		return false
	return true

func _encounter_check():
	var day = Clock.day
	var minor = false
	if randf() >= ENCOUNTER_CHANCE:
		if randf() >= MINOR_FIND_CHANCE:
			print("Distance check at ", int(total_traveled), " m: nothing")
			return
		minor = true

	var eligible = []
	var total = 0.0
	for s in scenarios:
		if _is_eligible(s, day, minor):
			eligible.append(s)
			total += s["base_weight"]
	if eligible.is_empty() or total <= 0.0:
		print("Distance check at ", int(total_traveled), " m: nothing eligible")
		return

	var roll = randf() * total
	var chosen = eligible[eligible.size() - 1]
	for s in eligible:
		if roll < s["base_weight"]:
			chosen = s
			break
		roll -= s["base_weight"]

	var outcome = _pick_outcome(chosen)
	last_fired_day[chosen["id"]] = day
	if chosen["unique_or_repeatable"] == "unique":
		fired_unique.append(chosen["id"])
	print("Distance check at ", int(total_traveled), " m: ", chosen["name"], " -> ", outcome["id"])
	scenario_triggered.emit(chosen, outcome)

func _pick_outcome(s):
	var outcomes = s["possible_outcomes"]
	var total = 0.0
	for o in outcomes:
		total += o["weight"]
	var roll = randf() * total
	for o in outcomes:
		if roll < o["weight"]:
			return o
		roll -= o["weight"]
	return outcomes[outcomes.size() - 1]
