extends CharacterBody3D

const SPEED = 4.5
const ATTACK_RANGE = 1.8
const ATTACK_DAMAGE = 20.0
const ATTACK_COOLDOWN = 3.0
const MAX_AGE = 50.0
const DESPAWN_DISTANCE = 110.0

var target = null
var age = 0.0
var attack_timer = 0.0
var retreat_timer = 0.0

func _ready():
	var col = CollisionShape3D.new()
	var shape = CapsuleShape3D.new()
	shape.radius = 0.5
	shape.height = 2.4
	col.shape = shape
	add_child(col)

	var mesh = MeshInstance3D.new()
	var cap = CapsuleMesh.new()
	cap.radius = 0.5
	cap.height = 2.4
	mesh.mesh = cap
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.03, 0.04)
	mesh.material_override = mat
	add_child(mesh)

	for side in [-1.0, 1.0]:
		var eye = MeshInstance3D.new()
		var sph = SphereMesh.new()
		sph.radius = 0.07
		sph.height = 0.14
		eye.mesh = sph
		var em = StandardMaterial3D.new()
		em.albedo_color = Color("ff2020")
		em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		eye.material_override = em
		eye.position = Vector3(0.18 * side, 0.7, -0.45)
		add_child(eye)

func _physics_process(delta):
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	age += delta
	attack_timer = max(attack_timer - delta, 0.0)
	retreat_timer = max(retreat_timer - delta, 0.0)

	var to_player = target.global_position - global_position
	var flat = Vector3(to_player.x, 0.0, to_player.z)
	var dist = flat.length()

	if age > MAX_AGE or dist > DESPAWN_DISTANCE:
		queue_free()
		return
	if age > 12.0 and Perception.night_factor() <= 0.0 and Perception.distortion < 0.2:
		queue_free()
		return

	if not is_on_floor():
		velocity += get_gravity() * delta
	var dir = Vector3.ZERO
	if dist > 0.01:
		dir = flat / dist
	if retreat_timer > 0.0:
		dir = -dir
	if Camp.fire_active():
		var fp = Camp.fire_position()
		if global_position.distance_to(fp) < 22.0:
			dir = Vector3(global_position.x - fp.x, 0.0, global_position.z - fp.z).normalized()
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	if dist > 0.5:
		look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
	move_and_slide()

	if dist < ATTACK_RANGE and attack_timer <= 0.0 and retreat_timer <= 0.0:
		_attack()

func _attack():
	attack_timer = ATTACK_COOLDOWN
	retreat_timer = 2.5
	Stats.change("health", -ATTACK_DAMAGE)
	Perception.add_spike(0.6)
	Audio.play_hit()
	ScenarioManager.message.emit("Something claws at you in the dark. -%d health" % int(ATTACK_DAMAGE))
