extends Node3D

## The distant sky is lit independently from the cargo bay.
func build() -> void:
	var field := FastNoiseLite.new()
	field.seed = 37129
	field.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	field.frequency = 0.009
	field.fractal_octaves = 7
	field.fractal_gain = 0.56
	var weather := NoiseTexture2D.new()
	weather.width = 1024
	weather.height = 1024
	weather.seamless = true
	weather.generate_mipmaps = true
	weather.noise = field

	var surface := ShaderMaterial.new()
	surface.shader = preload("res://scripts/orbit.gdshader")
	surface.set_shader_parameter("weather", weather)
	var shell := SphereMesh.new()
	shell.radius = 950.0
	shell.height = 1900.0
	shell.radial_segments = 24
	shell.rings = 12
	shell.material = surface
	var backdrop := MeshInstance3D.new()
	backdrop.name = "OrbitalSky"
	backdrop.mesh = shell
	backdrop.position.z = -50.0
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(backdrop)
