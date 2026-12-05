extends DirectionalLight3D

func _process(_delta):
	var angle = (Clock.time_of_day / 24.0) * 360.0 - 90.0
	rotation_degrees.x = -(angle + 180.0)
	light_energy = clamp(-sin(deg_to_rad(angle)) * 0.4, 0.0, 0.35)
