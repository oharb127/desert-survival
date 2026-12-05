extends WorldEnvironment

var day_top = Color("4f86c6")
var day_horizon = Color("b9c9d6")
var night_top = Color("05070f")
var night_horizon = Color("10162a")
var dusk_horizon = Color("c8703c")

func _process(_d):
	var a = deg_to_rad((Clock.time_of_day / 24.0) * 360.0 - 90.0)
	var s = sin(a)
	var light = clamp(s * 2.0 + 0.5, 0.0, 1.0)
	var dusk = clamp(1.0 - abs(s) * 4.0, 0.0, 1.0)
	var sky_mat = environment.sky.sky_material as ProceduralSkyMaterial
	sky_mat.sky_top_color = night_top.lerp(day_top, light)
	var h = night_horizon.lerp(day_horizon, light)
	sky_mat.sky_horizon_color = h.lerp(dusk_horizon, dusk * 0.7)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = night_top.lerp(Color("8a7a5a"), light)
	environment.ambient_light_energy = lerp(0.15, 1.0, light)
