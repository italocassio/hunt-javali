shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Fine moulded texture and soft satin response for the .308's synthetic shell.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 object_pos;
varying vec3 object_normal;

void vertex() {
	object_pos = VERTEX;
	object_normal = NORMAL;
}

float rounded_panel(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p) - half_size + radius;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

void fragment() {
	vec3 n = abs(normalize(object_normal));
	vec2 p = n.x > n.y ? (n.x > n.z ? object_pos.zy : object_pos.xy) : (n.y > n.z ? object_pos.zx : object_pos.xy);
	float grain = texture(noise_tex, p * 72.0).g;
	float broad = texture(noise_tex, p * 8.0).r;
	vec3 anthracite = vec3(0.032, 0.036, 0.039);
	// Millimetre-scale moulding follows both sides without a UV seam.
	vec2 side = vec2(-object_pos.z, object_pos.y) * 1000.0;
	vec2 rear = side - vec2(255.0, -65.0);
	rear.x += rear.y * 0.42;
	vec2 front = side - vec2(664.0, -22.0);
	front.y -= front.x * 0.022;
	float border = min(rounded_panel(rear, vec2(50.0, 19.0), 10.0),
			rounded_panel(front, vec2(99.0, 10.5), 7.0));
	float px = max(fwidth(border), 0.18);
	float panel = (1.0 - smoothstep(-px, px, border)) * smoothstep(0.28, 0.65, n.x);
	float edge = smoothstep(-2.0 - px, -2.0 + px, border);
	vec2 grid = side / vec2(3.5, 3.05);
	float footprint = max(fwidth(grid.x), fwidth(grid.y));
	grid.x += mod(floor(grid.y), 2.0) * 0.5;
	vec2 cell = fract(grid) - 0.5;
	float d = length(cell);
	float aa = clamp(footprint * 0.48, 0.018, 0.4);
	float dots = 1.0 - smoothstep(0.32 - aa, 0.32 + aa, d);
	float detail = 1.0 - smoothstep(0.20, 0.76, footprint);
	float dot_shape = mix(0.30, dots, detail);
	float rim = (cell.y - cell.x * 0.55) * dots * detail;
	vec3 base = anthracite * (0.88 + 0.20 * grain + 0.10 * broad);
	vec3 grip = vec3(0.010, 0.012, 0.014) + dot_shape * vec3(0.026, 0.029, 0.031) + rim * vec3(0.065);
	grip = mix(grip, anthracite * 0.32, edge);
	// Compatibility lights in sRGB. Match the linear studio's contrast in game.
	if (OUTPUT_IS_SRGB) {
		base = sqrt(base) * 0.71;
		grip = sqrt(max(grip, vec3(0.0))) * 0.60;
	}
	ALBEDO = mix(base, grip, panel) * mix(1.0, COLOR.a, 0.35);
	ROUGHNESS = mix(0.54 + (grain - 0.5) * 0.08, 0.69 - dot_shape * 0.13, panel);
	SPECULAR = 0.4;
	AO = COLOR.a;
}
