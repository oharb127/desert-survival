extends Node

const RECOVERY_RATE = 15.0

const SHADER_CODE = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float distortion : hint_range(0.0, 1.0) = 0.0;
uniform float time_s = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	float w = distortion * 0.012;
	uv.x += sin(uv.y * 18.0 + time_s * 1.7) * w;
	uv.y += cos(uv.x * 14.0 + time_s * 1.3) * w;
	float ca = distortion * 0.006;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(ca, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(ca, 0.0)).b;
	float gray = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(gray) * vec3(0.9, 0.95, 1.0), distortion * 0.7);
	float d = distance(SCREEN_UV, vec2(0.5));
	float vig = smoothstep(0.35, 0.85, d);
	col *= 1.0 - vig * (0.08 + distortion * 0.75);
	COLOR = vec4(col, 1.0);
}
"""

var stability = 100.0
var distortion = 0.0
var _spike = 0.0
var _t = 0.0
var mat

func _ready():
	var layer = CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh = Shader.new()
	sh.code = SHADER_CODE
	mat = ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func night_factor():
	var t = Clock.time_of_day
	if t >= 21.0 or t < 5.0:
		return 1.0
	if t >= 19.0:
		return (t - 19.0) / 2.0
	if t < 6.0:
		return 1.0 - (t - 5.0)
	return 0.0

func add_spike(amount):
	_spike = min(_spike + amount, 1.0)

func _input(event):
	if Routes.DEBUG and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G:
		add_spike(0.7)

func _process(delta):
	_t += delta
	_spike = max(_spike - delta * 0.5, 0.0)
	var target = 100.0
	target -= max(0.0, 50.0 - Stats.hydration) * 0.5
	target -= max(0.0, 50.0 - Stats.hunger) * 0.3
	target -= max(0.0, 60.0 - Stats.fatigue) * 0.5
	target -= max(0.0, 50.0 - Stats.health) * 0.4
	target -= night_factor() * 10.0
	target -= _spike * 40.0
	if Camp.near_fire(12.0):
		target = min(target + 12.0, 100.0)
	target = clamp(target, 0.0, 100.0)
	stability = move_toward(stability, target, RECOVERY_RATE * delta)
	Stats.focus = stability
	distortion = clamp((60.0 - stability) / 60.0, 0.0, 1.0)
	mat.set_shader_parameter("distortion", distortion)
	mat.set_shader_parameter("time_s", _t)
