shader_type spatial;
render_mode specular_disabled, cull_disabled;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = floor(wp.xz * 5.0) / 5.0;
	float n = noise(p * vec2(0.5, 1.1) + vec2(TIME * 0.35, TIME * 0.2)) * 0.6 + noise(p * 1.9 - vec2(TIME * 0.5, 0.0)) * 0.4;
	vec3 c = mix(vec3(0.05, 0.16, 0.25), vec3(0.10, 0.30, 0.38), floor(n * 5.0) / 4.0);
	if (n > 0.74) c = vec3(0.55, 0.72, 0.74);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
