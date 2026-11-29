extends MapEnvironmentBase
## Pantanal late afternoon: humid air, a bluer and paler sky, a low dense green-grey mist over the wetland and a
## low, warm sun. Not the dusty cerrado: the haze is cool, thicker (higher density) and tints the far field.
## Compatibility-safe: ProceduralSkyMaterial + exponential depth fog + one shadow-capable DirectionalLight3D,
## no full-screen pass (no adjustment, glow, SSAO, SSR). Green saturation comes from the green-tinted ambient
## (sky ground colours) and the cool fog, not from a colour-correction pass.

const SUN_COLOR: Color = Color(1.0, 0.78, 0.52)
const FOG_COLOR: Color = Color(0.58, 0.72, 0.68)


func _init() -> void:
	name = "PantanalEnvironment"
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _make_environment()
	add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-17.0, -36.0, 0.0)
	sun.light_color = SUN_COLOR
	sun.light_energy = 1.2
	sun.shadow_enabled = false
	sun.shadow_blur = 0.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	add_child(sun)


static func _make_environment() -> Environment:
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.38, 0.70)
	sky_mat.sky_horizon_color = Color(0.60, 0.75, 0.74)
	sky_mat.sky_curve = 0.2
	sky_mat.sky_energy_multiplier = 1.0
	sky_mat.ground_horizon_color = Color(0.58, 0.72, 0.68)
	sky_mat.ground_bottom_color = Color(0.14, 0.26, 0.18)
	sky_mat.ground_curve = 0.05
	sky_mat.sun_angle_max = 34.0
	sky_mat.sun_curve = 0.14
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = FOG_COLOR
	env.fog_light_energy = 1.0
	env.fog_density = 0.0052
	env.fog_sky_affect = 0.7
	env.fog_sun_scatter = 0.25
	return env
