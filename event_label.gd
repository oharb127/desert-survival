extends Label
# Small message box (bottom of the stat area). Fades out after a few seconds.

const SHOW_SECONDS = 5.0
var _tween = null

func _ready():
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.03, 0.78)
	sb.border_color = Color("c8a860")
	sb.border_width_left = 3
	sb.set_content_margin_all(10)
	add_theme_stylebox_override("normal", sb)
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_color", Color("e8e0d0"))
	modulate.a = 0.0
	ScenarioManager.message.connect(_on_message)

func _on_message(t):
	text = t
	reset_size()
	modulate.a = 1.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(SHOW_SECONDS)
	_tween.tween_property(self, "modulate:a", 0.0, 1.0)
