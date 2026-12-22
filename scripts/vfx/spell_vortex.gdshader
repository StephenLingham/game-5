shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float age = 0.0;

void vertex() {
	MODELVIEW_MATRIX = mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		MODELVIEW_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float theta = atan(p.y, p.x + 0.00001);
	float flow = log(max(radius, 0.17));
	float phase = 2.0 * theta + flow * 8.6 - age * 4.3;
	float arm = max(0.0, cos(phase + sin(theta * 3.0 - age * 2.1) * 0.27));
	arm *= arm;
	float threads = pow(max(0.0, cos(phase * 2.0 + sin(theta * 7.0) * 0.48)), 8.0);
	float falloff = 1.0 - smoothstep(0.37, 0.97, radius);
	float haze = 0.75 + 0.25 * sin(theta * 12.0 + flow * 31.0 - age * 2.4);
	float rim = exp(-abs(radius - 0.296) / 0.023);
	float halo = exp(-abs(radius - 0.335) / 0.16);
	float arms = (arm * haze * 0.78 + threads * arm * 0.29 + 0.21) * falloff;
	float hot = rim * (0.49 + 0.35 * cos(phase)) + threads * arm * falloff * 0.38;
	vec3 violet = mix(vec3(0.37, 0.14, 1.0), vec3(0.75, 0.19, 1.0), arm);
	float mask = smoothstep(0.269, 0.299, radius) * (1.0 - smoothstep(0.90, 1.0, radius));
	float glow = clamp(arms + halo * 0.35 + hot * 0.65, 0.0, 1.0) * mask;
	// A violet veil under the additive spiral keeps its color over pale arena tiles.
	ALPHA = clamp(arms * 0.54 + halo * 0.48 + rim * 0.27, 0.0, 0.78) * mask;
	vec3 lit = mix(violet, vec3(0.94, 0.66, 1.0), clamp(hot, 0.0, 1.0));
	ALBEDO = vec3(0.095, 0.022, 0.18) * ALPHA + lit * glow * 0.67;
}
