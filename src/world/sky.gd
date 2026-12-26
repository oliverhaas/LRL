extends Node3D
## Sunny summer afternoon: a blue sky with cumulus clouds drifting on a dome, a warm sun with soft
## shadows, ambient occlusion, and haze that only touches the far ends of the streets and the hills.

const SUN := Vector3(-41, -58, 0)  ## high and from the west-southwest: both sidewalks get sun
const DRIFT := 0.0011  ## radians a second

var _dome: MeshInstance3D
var _env := Environment.new()
var _sun := DirectionalLight3D.new()


## Unit vector toward the sun.
static func to_sun() -> Vector3:
	return Basis.from_euler(SUN * PI / 180.0).z


func _ready() -> void:
	var clouds: Texture2D = preload("res://assets/textures/clouds.webp")
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://src/world/shaders/sky.gdshader")
	sky_mat.set_shader_parameter("clouds", clouds)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := _env
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.95, 0.86, 0.74)
	env.ambient_light_sky_contribution = 0.7
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white = 6.0
	env.tonemap_agx_contrast = 1.35
	env.tonemap_exposure = 1.22
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 2.0
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_bloom = 0.02
	# depth fog only far away: the near streets stay crisp, the hills turn blue
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.70, 0.82, 0.94)
	env.fog_density = 0.62
	env.fog_depth_begin = 110.0
	env.fog_depth_end = 1100.0
	env.fog_depth_curve = 0.9
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.16
	env.adjustment_contrast = 1.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := _sun
	sun.rotation_degrees = SUN
	sun.light_color = Color(1.0, 0.91, 0.75)
	sun.light_energy = 2.35
	# no angular size: its wide penumbra is drawn with a dither pattern that shows on pale paving
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.shadow_normal_bias = 3.0
	sun.shadow_bias = 0.08
	sun.directional_shadow_max_distance = 150.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.45
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	_dome = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.is_hemisphere = true
	ball.radial_segments = 48
	ball.rings = 16
	_dome.mesh = ball
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/world/shaders/clouds.gdshader")
	mat.set_shader_parameter("clouds", clouds)
	mat.render_priority = -100
	_dome.material_override = mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	_dome.ignore_occlusion_culling = true
	add_child(_dome)
	add_to_group("graphics")


func set_graphics(g: Dictionary) -> void:
	_env.ssao_enabled = g.ssao
	_env.ssil_enabled = g.ssil
	_env.glow_enabled = g.glow
	_sun.directional_shadow_max_distance = g.reach
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if g.splits == 4 \
		else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_split_1 = 0.07 if g.splits == 4 else 0.2


func _process(dt: float) -> void:
	_dome.rotation.y += dt * DRIFT
