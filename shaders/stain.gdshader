shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_never;
uniform sampler2D tex : source_color, filter_nearest;
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) discard;
	ALBEDO = COLOR.rgb * c.r;
}
