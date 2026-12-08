extends CharacterBody3D

const SPEED = 5.0
const SPRINT_SPEED = 8.0
const JUMP_VELOCITY = 4.5
const MOUSE_SENS = 0.002

@onready var head = $Head
var prompt

func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var layer = CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	prompt = Label.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.03, 0.8)
	sb.border_color = Color("c8a860")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	prompt.add_theme_stylebox_override("normal", sb)
	prompt.add_theme_font_size_override("font_size", 18)
	prompt.add_theme_color_override("font_color", Color("e8e0d0"))
	prompt.visible = false
	layer.add_child(prompt)

func _input(event):
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		head.rotate_x(-event.relative.y * MOUSE_SENS)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-85), deg_to_rad(85))
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		_try_search()

func _process(_d):
	var txt = ""
	if not (Stats.sleeping or Stats.menu_open or Stats.is_dead()):
		var node = _nearest_searchable()
		if node != null:
			if node.get_meta("kind", "structure") == "cache":
				txt = "[E]  Dig up"
			elif node.get_meta("spawn", {}).get("kind", "structure") == "person":
				txt = "[E]  Talk"
			else:
				txt = "[E]  Search"
		elif Checkpoints.nearest_in_reach(global_position) != null:
			txt = "[E]  Search"
	prompt.visible = txt != ""
	if prompt.visible:
		prompt.text = txt
		var vp = get_viewport().get_visible_rect().size
		prompt.position = Vector2((vp.x - prompt.size.x) / 2.0, vp.y * 0.62)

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

func _loot_lines(res):
	var out = []
	for g in res["got"]:
		out.append(g)
	for l in res["lost"]:
		out.append("No room for: " + l)
	return out

func _nearest_searchable():
	var best = null
	var best_d = Checkpoints.reach
	for node in get_tree().get_nodes_in_group("searchable"):
		if node.get_meta("searched"):
			continue
		var d = Checkpoints.edge_distance(node, global_position)
		if d <= best_d:
			best_d = d
			best = node
	return best

func _try_search():
	if Stats.sleeping or Stats.menu_open:
		return
	var node = _nearest_searchable()
	if node == null:
		Checkpoints.try_interact(self)
		return
	if node.get_meta("kind", "structure") == "cache":
		node.set_meta("searched", true)
		Leads.complete(node)
		node.queue_free()
		var cres = Inventory.add_many(Items.roll_loot({"hydration": 30, "hunger": 25}, "cache"))
		var clines = _loot_lines(cres)
		if clines.is_empty():
			clines.append("Nothing useful")
		ScenePopup.show_scene("loot", "Buried Cache", "You dug up the cache.", clines)
		return
	var s = node.get_meta("scenario")
	var sp = node.get_meta("spawn")
	if sp.get("kind", "structure") == "person":
		Dialogue.open(node)
		return
	node.set_meta("searched", true)
	var res = Inventory.add_many(Items.roll_loot(sp.get("loot", {}), sp.get("kind", "structure")))
	var lines = _loot_lines(res)
	var text = sp.get("search_text", "You search it.")
	var scene = "loot"
	if res["got"].size() == 0:
		scene = "empty"
	if randf() < sp.get("lead_chance", 0.0):
		Leads.add_random_lead()
		lines.append("A map mark was added to your compass (hold Left Alt)")
	if randf() < sp.get("clue_chance", 0.0):
		var clue = Clues.add_random_clue(s["name"])
		if clue != null:
			scene = "letter"
			text += "\n\n" + clue["text"]
			lines.append("New note in your journal (J)")
	if lines.is_empty():
		lines.append("Nothing useful")
	ScenePopup.show_scene(scene, s["name"], text, lines)
