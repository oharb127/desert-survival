extends Node
# Plays short UI / action sounds: Sfx.play("open")

const DIR = "res://audio/"
const FILES = {
	"open": "sfx_open.wav",
	"close": "sfx_close.wav",
	"move": "sfx_move.wav",
	"use": "sfx_use.wav",
	"pickup": "sfx_pickup.wav",
	"chest": "sfx_chest.wav",
	"paper": "sfx_paper.wav",
}

var _streams = {}
var _players = []
var _next = 0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 6:
		var p = AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for key in FILES:
		var path = DIR + FILES[key]
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
		else:
			print("Sfx: missing ", path)

func play(sfx_name, db = -6.0):
	if not _streams.has(sfx_name):
		return
	var p = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = db
	p.play()
