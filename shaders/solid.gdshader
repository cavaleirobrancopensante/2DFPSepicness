// Walls, floors and roofs: one tiling picture, lit in flat planes.
shader_type spatial;
render_mode specular_disabled, cull_disabled;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float ghost = 0.0;
uniform float glow = 0.0;

void fragment() {
	vec3 c = texture(tex, UV).rgb * tint;
	if (ghost > 0.5) {
		vec2 p = floor(FRAGCOORD.xy);
		if (mod(p.x + p.y, 2.0) < 1.0) discard;
		EMISSION = tint * 0.5;
	}
	ALBEDO = c;
	EMISSION += c * glow;
	ROUGHNESS = 1.0;
}
