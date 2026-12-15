shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.0;

void vertex() {
	MODELVIEW_MATRIX = mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		MODELVIEW_MATRIX[3]);
}

void fragment() {
	float distance = length(UV * 2.0 - 1.0);
	float halo = pow(max(0.0, 1.0 - distance), 2.3);
	float center = 1.0 - smoothstep(0.0, 0.32, distance);
	ALBEDO = mix(tint.rgb, vec3(1.0), center * 0.82);
	ALPHA = (halo * 0.77 + center * 0.2) * strength;
}
