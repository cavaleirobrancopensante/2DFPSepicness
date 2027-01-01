// The heavens on the inside of a great ball that follows the eye.
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, depth_draw_never, shadows_disabled;
uniform vec3 top : source_color = vec3(0.2, 0.4, 0.7);
uniform vec3 low : source_color = vec3(0.7, 0.75, 0.8);
uniform vec3 cloud : source_color = vec3(1.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float night = 0.0;
uniform float blood = 0.0;
varying vec3 d;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { d = VERTEX; }
void fragment() {
	vec3 v = normalize(d);
	float h = clamp(v.y, 0.0, 1.0);
	float q = floor(pow(h, 0.55) * 14.0 + hash(floor(FRAGCOORD.xy)) * 0.9) / 14.0;
	vec3 c = mix(low, top, clamp(q, 0.0, 1.0));
	if (v.y > 0.02) {
		vec2 p = v.xz / (v.y + 0.12);
		vec2 g = floor(p * 46.0);
		float star = step(0.9935, hash(g)) * night;
		c += vec3(star) * (0.5 + 0.5 * sin(TIME * 2.0 + hash(g + 3.0) * 30.0));
		vec2 cp = floor((p * 1.6 + 41.3 + vec2(TIME * 0.008, TIME * 0.003)) * 30.0) / 30.0;
		float n = noise(cp * 1.6) * 0.55 + noise(cp * 3.7) * 0.3 + noise(cp * 8.0) * 0.15;
		float k = smoothstep(0.02, 0.2, v.y);
		if (n > 0.56) c = mix(c, cloud * (n > 0.66 ? 1.0 : 0.86), 0.85 * k);
	}
	float s = dot(v, normalize(sun_dir));
	if (s > 0.9965) c = vec3(1.0, 0.93, 0.66);
	else if (s > 0.991) c = mix(c, vec3(1.0, 0.86, 0.55), 0.35);
	float m = dot(v, normalize(-sun_dir));
	if (m > 0.9972) c = mix(vec3(0.86, 0.89, 0.95), vec3(0.9, 0.2, 0.14), blood) * (noise(v.xz * 90.0) > 0.62 ? 0.8 : 1.0);
	ALBEDO = c;
}
