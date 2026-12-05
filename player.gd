extends CharacterBody3D

const SPEED = 5.0
const SPRINT_SPEED = 8.0
const JUMP_VELOCITY = 4.5
const MOUSE_SENS = 0.002

@onready var head = $Head

func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event):
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		head.rotate_x(-event.relative.y * MOUSE_SENS)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-85), deg_to_rad(85))
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		_try_search()

func _physics_process(delta):
	if not is_on_floor():
		velocity += get_gravity() * delta
	if Stats.sleeping or Stats.menu_open:
		Stats.sprinting = false
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	if Input.is_key_pressed(KEY_SPACE) and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var x = int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A))
	var z = int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))
	var moving = x != 0 or z != 0
	var can_sprint = Stats.stamina > 15.0 or (Stats.sprinting and Stats.stamina > 0.0)
	var sprint = Input.is_key_pressed(KEY_SHIFT) and moving and can_sprint
	Stats.sprinting = sprint
	var speed = SPRINT_SPEED if sprint else SPEED
	var direction = (transform.basis * Vector3(x, 0, z)).normalized()

	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()

func _loot_message(base, res):
	var msg = base
	if res["got"].size() > 0:
		msg += "\nFound: " + ", ".join(res["got"])
	else:
		msg += "\nYou find nothing useful."
	if res["lost"].size() > 0:
		msg += "\nNo room for: " + ", ".join(res["lost"])
	return msg

func _try_search():
	if Stats.sleeping or Stats.menu_open:
		return
	for node in get_tree().get_nodes_in_group("searchable"):
		if node.get_meta("searched"):
			continue
		if global_position.distance_to(node.global_position) >= 8.0:
			continue
		if node.get_meta("kind", "structure") == "cache":
			node.set_meta("searched", true)
			Leads.complete(node)
			node.queue_free()
			var cres = Inventory.add_many(Items.roll_loot({"hydration": 30, "hunger": 25}, "cache"))
			ScenarioManager.message.emit(_loot_message("You dug up the cache.", cres))
			return
		var s = node.get_meta("scenario")
		var sp = node.get_meta("spawn")
		if sp.get("kind", "structure") == "person":
			Dialogue.open(node)
			return
		node.set_meta("searched", true)
		var res = Inventory.add_many(Items.roll_loot(sp.get("loot", {}), sp.get("kind", "structure")))
		var msg = _loot_message(sp.get("search_text", "You search it."), res)
		if randf() < sp.get("lead_chance", 0.0):
			Leads.add_random_lead()
			msg += "\nA map mark was added to your compass (hold Left Alt)."
		if randf() < sp.get("clue_chance", 0.0):
			var clue = Clues.add_random_clue(s["name"])
			if clue != null:
				msg += "\nYou found a note. Press J to read it."
		ScenarioManager.message.emit(msg)
		return
