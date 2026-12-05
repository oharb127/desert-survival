extends DirectionalLight3D

func _process(_delta):
	var angle = (Clock.time_of_day / 24.0) * 360.0 - 90.0
	rotation_degrees.x = -angle
	light_energy = clamp(sin(deg_to_rad(angle)) * 1.5, 0.0, 1.2)
