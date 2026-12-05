extends Label

func _ready():
	ScenarioManager.message.connect(_on_message)

func _on_message(t):
	text = t
