shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Champagne and graphite finishes share one material in both renderers.
vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
}
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float metal = step(1.5, UV2.x);
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : srgb_to_linear(COLOR.rgb);
	// Broad satin highlights follow the geometry even in indirect outdoor light.
	float graze = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float band = smoothstep(0.048, 0.079, local_pos.y);
	base *= mix(1.0, 0.83 + band * 0.23, metal);
	ALBEDO = base;
	METALLIC = metal * (OUTPUT_IS_SRGB ? 0.37 : 0.58);
	ROUGHNESS = clamp(UV2.x - 2.0 * metal, 0.04, 1.0);
	SPECULAR = 0.48;
	EMISSION = base * metal * (OUTPUT_IS_SRGB ? 0.21 : 0.045) + base * graze * 0.14;
}
