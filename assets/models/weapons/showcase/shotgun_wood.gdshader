shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Satin chestnut. Grain follows the slope of the rear piece, with the more
// regular fibres of the front piece flowing straight along its carved surface.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 heartwood : source_color = vec3(0.225, 0.133, 0.086);
uniform vec3 sapwood : source_color = vec3(0.428, 0.297, 0.192);
uniform float satin : hint_range(0.1, 0.9) = 0.56;
uniform vec3 flutes; // first centre, spacing, count

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float along = -local_pos.z;
	float front = step(0.5, along);
	float across = local_pos.y + local_pos.x * 0.42 - along * mix(0.152, 0.015, front);
	// Long bands of uneven width, crossed by fine fibres and occasional pores.
	vec2 warp = texture(noise_tex, vec2(along * 0.60, across * 1.7 + 0.37)).rg - 0.5;
	float grain = across + warp.x * 0.012 + warp.y * 0.0025;
	vec2 bands = texture(noise_tex, vec2(grain * 6.5, along * 0.33)).rg;
	vec2 strands = texture(noise_tex, vec2(grain * 33.0, along * 0.75)).rg;
	float pores = texture(noise_tex, vec2(grain * 64.0, along * 5.0)).g;
	float rings = grain * 236.0 + bands.r * 2.15 + strands.r * 0.26;
	float line = 0.5 + 0.5 * cos(6.283185 * rings);
	// Fade thin lines as they approach pixel size in the shop and on distant players.
	float contrast = 1.0 - smoothstep(0.20, 0.62, fwidth(rings));
	float latewood = smoothstep(0.55, 0.99, line) * contrast;
	float lightness = 0.50 + (bands.r - 0.5) * 0.69 + (bands.g - 0.5) * 0.35
			+ (strands.g - 0.5) * 0.56 + front * 0.06;
	vec3 wood = mix(heartwood, sapwood, clamp(lightness, 0.0, 1.0));
	wood *= 1.0 - 0.19 * latewood + 0.27 * (pores - 0.5);
	// Darken the carved valleys, also suggesting the relief on the lower-detail mesh.
	float index = (along - flutes.x) / flutes.y;
	float distance_to_cut = abs(index - clamp(round(index), 0.0, flutes.z - 1.0));
	float cut = 1.0 - smoothstep(0.07, 0.31, distance_to_cut);
	cut *= 1.0 - smoothstep(-0.013, -0.006, local_pos.y);
	cut *= 1.0 - smoothstep(0.25, 0.85, fwidth(index));
	ALBEDO = wood * mix(0.35, 1.0, COLOR.a) * (1.0 - 0.62 * cut);
	ROUGHNESS = satin + 0.06 * latewood + 0.10 * (strands.g - 0.5);
	SPECULAR = 0.24 - 0.18 * cut;
	AO = COLOR.a;
}
