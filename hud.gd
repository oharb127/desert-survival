extends Label

func _process(_d):
	var h = int(Clock.time_of_day)
	var m = int((Clock.time_of_day - h) * 60)
	text = "Day %d  %02d:%02d" % [Clock.day, h, m]
