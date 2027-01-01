shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float bright = 1.0;
void vertex() {
	// a crumb against the eye would fill the whole view
	float s = length(MODEL_MATRIX[0].xyz) * smoothstep(0.4, 2.6, distance(INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() { ALBEDO = COLOR.rgb * mix(1.0, bright, COLOR.a); }
