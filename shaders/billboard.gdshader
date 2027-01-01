// Every flat sprite standing in the world: it turns round its own foot to face the eye.
shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_opaque;
uniform sampler2D tex : source_color, filter_nearest;
uniform float frames = 1.0;
uniform float frame = 0.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 flash : source_color = vec3(1.0);
uniform float flash_amount = 0.0;
uniform float glow = 0.0;
uniform float mirror = 0.0;
uniform float lie = 0.0;

void vertex() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 f = eye - at;
	f.y *= lie;
	f = normalize(f + vec3(0.0001, 0.0, 0.0));
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	vec3 u = cross(f, r);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(r * sx, 0.0), vec4(u * sy, 0.0), vec4(f, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float x = mix(UV.x, 1.0 - UV.x, step(0.5, mirror));
	vec4 c = texture(tex, vec2((floor(frame + 0.5) + x) / frames, UV.y));
	if (c.a < 0.5) discard;
	c.rgb = mix(c.rgb * tint, flash, flash_amount);
	ALBEDO = c.rgb;
	EMISSION = c.rgb * max(glow, flash_amount);
	ROUGHNESS = 1.0;
}

// Flat art has no surface to shade: every light reaches the whole picture alike.
void light() {
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * 0.318 * (LIGHT_IS_DIRECTIONAL ? 0.75 : 0.9);
}
