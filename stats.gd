extends Node

signal died

const FATIGUE_CURVE = [[0.0, 100.0], [18.0, 85.0], [24.0, 60.0], [36.0, 30.0], [48.0, 0.0]]
const STAMINA_MAX = [100.0, 90.0, 65.0, 45.0]
const STAMINA_REGEN = [18.0, 14.0, 9.0, 4.0]
const SPRINT_DRAIN = 20.0
const SLEEP_SECONDS_PER_HOUR = 1.5
const SLEEP_RECOVERY = 3.0
const SLEEP_NEEDS_MULT = 0.5
const HUNGER_PER_HOUR = 4.0
const THIRST_PER_HOUR = 6.0
const DAMAGE_PER_HOUR = 5.0
const HEAL_PER_HOUR = 1.0

var health = 100.0
var hydration = 100.0
var hunger = 100.0
var fatigue = 100.0
var stamina = 100.0
var focus = 100.0
var hours_awake = 0.0
var sleeping = false
var sleep_hours_left = 0.0
var menu_open = false
var sprinting = false
var _dead = false
var overlay
var sleep_label

func _ready():
	var layer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.8)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.visible = false
	layer.add_child(overlay)
	sleep_label = Label.new()
	sleep_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sleep_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sleep_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sleep_label.add_theme_font_size_override("font_size", 28)
	overlay.add_child(sleep_label)

func is_dead():
	return _dead

func _any_menu_open():
	for n in ["SleepUI", "Dialogue", "Inventory"]:
		var node = get_node_or_null("/root/" + n)
		if node != null and node.panel != null and node.panel.visible:
			return true
	return false

func _input(event):
	if _dead and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_respawn()

func _respawn():
	revive()
	var sg = get_node_or_null("/root/SaveGame")
	if sg != null and FileAccess.file_exists("user://save.json"):
		sg.load_game()
	health = max(health, 50.0)
	hydration = max(hydration, 50.0)
	hunger = max(hunger, 50.0)
	hours_awake = min(hours_awake, 12.0)

func revive():
	_dead = false
	overlay.visible = false

func start_sleep(hours):
	if _dead or sleeping:
		return
	sleeping = true
	sleep_hours_left = float(hours)
	Clock.time_scale = Clock.DAY_LENGTH_SECONDS / 24.0 / SLEEP_SECONDS_PER_HOUR
	overlay.visible = true

func wake_up():
	if not sleeping:
		return
	sleeping = false
	sleep_hours_left = 0.0
	Clock.time_scale = 1.0
	overlay.visible = false
	ScenarioManager.message.emit("You wake up.")

func _stage_for(h):
	if h < 18.0:
		return 0
	if h < 24.0:
		return 1
	if h < 36.0:
		return 2
	return 3

func stage():
	return _stage_for(hours_awake)

func _fatigue_from_hours(h):
	for i in range(FATIGUE_CURVE.size() - 1):
		var a = FATIGUE_CURVE[i]
		var b = FATIGUE_CURVE[i + 1]
		if h <= b[0]:
			return lerp(a[1], b[1], (h - a[0]) / (b[0] - a[0]))
	return 0.0

func predict_sleep(hours):
	var awake_after = max(hours_awake - hours * SLEEP_RECOVERY * Camp.sleep_quality(), 0.0)
	var hunger_rate = HUNGER_PER_HOUR * SLEEP_NEEDS_MULT
	var thirst_rate = THIRST_PER_HOUR * SLEEP_NEEDS_MULT
	var hunger_after = max(hunger - hunger_rate * hours, 0.0)
	var hydration_after = max(hydration - thirst_rate * hours, 0.0)
	var safe_hours = min(hunger / hunger_rate, hydration / thirst_rate)
	var health_after = health
	if hours <= safe_hours:
		health_after = min(health + HEAL_PER_HOUR * hours, 100.0)
	else:
		health_after = max(health + HEAL_PER_HOUR * safe_hours - DAMAGE_PER_HOUR * (hours - safe_hours), 0.0)
	return {
		"fatigue": _fatigue_from_hours(awake_after),
		"stamina": STAMINA_MAX[_stage_for(awake_after)],
		"hunger": hunger_after,
		"hydration": hydration_after,
		"health": health_after,
	}

func _process(delta):
	menu_open = _any_menu_open()
	if _dead:
		return
	var hours = Clock.game_hours(delta)
	if sleeping:
		hours_awake = max(hours_awake - hours * SLEEP_RECOVERY * Camp.sleep_quality(), 0.0)
		sleep_hours_left -= hours
		sleep_label.text = "Sleeping...\n%d h left\nPress Z to wake up" % int(ceil(max(sleep_hours_left, 0.0)))
		if sleep_hours_left <= 0.0:
			wake_up()
	else:
		hours_awake += hours
	fatigue = _fatigue_from_hours(hours_awake)
	var s = stage()

	var thirst_mult = 1.0
	var hunger_mult = 1.0
	if sleeping:
		thirst_mult = SLEEP_NEEDS_MULT
		hunger_mult = SLEEP_NEEDS_MULT
	elif sprinting:
		thirst_mult = 2.0
	hunger = max(hunger - HUNGER_PER_HOUR * hunger_mult * hours, 0.0)
	hydration = max(hydration - THIRST_PER_HOUR * thirst_mult * hours, 0.0)

	if sleeping:
		stamina = STAMINA_MAX[s]
	elif sprinting:
		stamina = max(stamina - SPRINT_DRAIN * delta, 0.0)
	else:
		stamina = min(stamina + STAMINA_REGEN[s] * delta, STAMINA_MAX[s])
	stamina = min(stamina, STAMINA_MAX[s])

	if hunger <= 0.0 or hydration <= 0.0 or fatigue <= 0.0:
		health = max(health - DAMAGE_PER_HOUR * hours, 0.0)
	else:
		health = min(health + HEAL_PER_HOUR * hours, 100.0)

	if health <= 0.0:
		_dead = true
		wake_up()
		sleep_label.text = "You died.\nPress R to load your last save"
		overlay.visible = true
		died.emit()

func change(stat_name, amount):
	set(stat_name, clamp(get(stat_name) + amount, 0.0, 100.0))
