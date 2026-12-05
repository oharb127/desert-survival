extends Node

const SHADER_CODE = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
const int R = 3;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 base = texture(screen_tex, SCREEN_UV).rgb;
	vec3 m0 = vec3(0.0);
	vec3 m1 = vec3(0.0);
	vec3 m2 = vec3(0.0);
	vec3 m3 = vec3(0.0);
	vec3 s0 = vec3(0.0);
	vec3 s1 = vec3(0.0);
	vec3 s2 = vec3(0.0);
	vec3 s3 = vec3(0.0);
	for (int j = -R; j <= R; j++) {
		for (int i = -R; i <= R; i++) {
			vec3 c = texture(screen_tex, SCREEN_UV + vec2(float(i), float(j)) * px).rgb;
			if (i <= 0 && j <= 0) { m0 += c; s0 += c * c; }
			if (i >= 0 && j <= 0) { m1 += c; s1 += c * c; }
			if (i >= 0 && j >= 0) { m2 += c; s2 += c * c; }
			if (i <= 0 && j >= 0) { m3 += c; s3 += c * c; }
		}
	}
	float n = float((R + 1) * (R + 1));
	m0 /= n;
	m1 /= n;
	m2 /= n;
	m3 /= n;
	s0 = abs(s0 / n - m0 * m0);
	s1 = abs(s1 / n - m1 * m1);
	s2 = abs(s2 / n - m2 * m2);
	s3 = abs(s3 / n - m3 * m3);
	float v0 = s0.r + s0.g + s0.b;
	float v1 = s1.r + s1.g + s1.b;
	float v2 = s2.r + s2.g + s2.b;
	float v3 = s3.r + s3.g + s3.b;
	vec3 result = m0;
	float best = v0;
	if (v1 < best) { best = v1; result = m1; }
	if (v2 < best) { best = v2; result = m2; }
	if (v3 < best) { best = v3; result = m3; }

	float gray = dot(result, vec3(0.299, 0.587, 0.114));
	result = mix(vec3(gray), result, 1.08);
	result = (result - 0.5) * 1.06 + 0.5 + vec3(0.02, 0.01, -0.01);
	float grain = fract(sin(dot(SCREEN_UV * vec2(1920.0, 1080.0), vec2(12.9898, 78.233))) * 43758.5453);
	result += (grain - 0.5) * 0.025;
	COLOR = vec4(mix(base, clamp(result, 0.0, 1.0), strength), 1.0);
}
"""

var mat
var rect
var enabled = true
var _styled = false

func _ready():
	var layer = CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh = Shader.new()
	sh.code = SHADER_CODE
	mat = ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		enabled = not enabled
		rect.visible = enabled

func _process(_d):
	if _styled:
		return
	var scene = get_tree().current_scene
	if scene == null or not scene.has_node("Player"):
		return
	_styled = true
	_style_ground(scene)
	_scatter(scene)

func _style_ground(scene):
	var mi = scene.get_node_or_null("Ground/MeshInstance3D")
	if mi == null:
		print("Painter: Ground/MeshInstance3D not found, skipping ground style")
		return
	var noise = FastNoiseLite.new()
	noise.frequency = 0.02
	var grad = Gradient.new()
	grad.set_color(0, Color("c2a063"))
	grad.set_color(1, Color("e6cd92"))
	var tex = NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	var gmat = StandardMaterial3D.new()
	gmat.albedo_texture = tex
	gmat.uv1_scale = Vector3(150, 150, 1)
	gmat.roughness = 1.0
	mi.material_override = gmat

func _rock_mesh():
	var m = SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 8
	m.rings = 4
	var mt = StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.roughness = 1.0
	m.material = mt
	return m

func _cactus_mesh():
	var m = CapsuleMesh.new()
	m.radius = 0.3
	m.height = 3.2
	m.radial_segments = 8
	m.rings = 3
	var mt = StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.roughness = 1.0
	m.material = mt
	return m

func _scatter(scene):
	var rng = RandomNumberGenerator.new()
	rng.seed = 12345
	_make_multimesh(scene, _rock_mesh(), 900, rng, "rock")
	_make_multimesh(scene, _cactus_mesh(), 350, rng, "cactus")

func _make_multimesh(scene, mesh, count, rng, kind):
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var x = rng.randf_range(-1400.0, 1400.0)
		var z = rng.randf_range(-1400.0, 1400.0)
		if Vector2(x, z).length() < 12.0:
			x += 30.0
		var yaw = rng.randf() * TAU
		var t = Transform3D()
		var col = Color.WHITE
		if kind == "rock":
			var sc = rng.randf_range(0.6, 3.0)
			var sy = sc * rng.randf_range(0.4, 0.8)
			var sz = sc * rng.randf_range(0.7, 1.3)
			var b = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sc, sy, sz))
			t = Transform3D(b, Vector3(x, sy * 0.15, z))
			var g = rng.randf_range(0.35, 0.6)
			col = Color(g * 1.1, g * 0.95, g * 0.8)
		else:
			var sc2 = rng.randf_range(0.7, 1.6)
			var b2 = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sc2, sc2, sc2))
			t = Transform3D(b2, Vector3(x, 1.6 * sc2, z))
			col = Color(0.18, rng.randf_range(0.32, 0.45), 0.2)
		mm.set_instance_transform(i, t)
		mm.set_instance_color(i, col)
	var inst = MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.custom_aabb = AABB(Vector3(-1500, -5, -1500), Vector3(3000, 30, 3000))
	scene.add_child(inst)
