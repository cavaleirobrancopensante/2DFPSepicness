shader_type spatial;
render_mode specular_disabled;
uniform sampler2D t_grass : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D t_dirt : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D t_forest : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D t_sand : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D t_cobble : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D t_flesh : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D t_cliff : source_color, filter_nearest_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wp = VERTEX;
	wn = NORMAL;
}

void fragment() {
	vec2 uv = wp.xz / 3.0;
	// pixel-sized wobble on the borders between grounds, so they meet in teeth, not in a blur
	vec2 px = floor(wp.xz * 10.0) / 10.0;
	float w = (noise(px * 1.3) - 0.5) * 0.5 + (hash(px) - 0.5) * 0.25;
	vec3 c = texture(t_grass, uv).rgb;
	float n = noise(px * 0.06);
	c *= 0.82 + 0.36 * n;
	if (COLOR.g + w > 0.5) c = texture(t_forest, uv).rgb * 0.8;
	if (COLOR.b + w > 0.5) c = texture(t_sand, uv).rgb;
	if (COLOR.r + w > 0.5) c = texture(t_dirt, uv).rgb;
	if (UV2.y + w * 0.5 > 0.5) c = texture(t_cobble, uv).rgb;
	if (UV2.x + w > 0.5) c = texture(t_flesh, uv).rgb;
	if (normalize(wn).y < 0.80 + w * 0.08) {
		vec3 a = abs(wn);
		vec2 cu = a.x > a.z ? wp.zy : wp.xy;
		c = texture(t_cliff, cu / 3.5).rgb;
	}
	if (wp.y < 0.7 + w * 0.5) c *= 0.72;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
