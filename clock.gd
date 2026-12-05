extends Node

signal new_day(day)
signal hour_changed(hour)

const DAY_LENGTH_SECONDS = 900.0  # real seconds per full day (test value, raise later)

var day = 1
var time_of_day = 8.0
var time_scale = 1.0
var _last_hour = 8

func game_hours(delta):
	return delta * 24.0 / DAY_LENGTH_SECONDS * time_scale

func _process(delta):
	time_of_day += game_hours(delta)
	while time_of_day >= 24.0:
		time_of_day -= 24.0
		day += 1
		new_day.emit(day)
	var h = int(time_of_day)
	if h != _last_hour:
		_last_hour = h
		hour_changed.emit(h)
