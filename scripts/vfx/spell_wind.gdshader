shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float age = 0.0;

void fragment() {
	float height = 1.0 - UV.y;
	float wrap = UV.x * 2.0 + height * 2.7 - age * 3.5;
	float helix = abs(fract(wrap) - 0.5);
	float folds = sin(TAU * (UV.x * 5.0 + height * 2.0 + age * 0.85));
	float ridge = 1.0 - smoothstep(0.023, 0.077, helix);
	float air = 1.0 - smoothstep(0.03, 0.26, helix);
	float envelope = smoothstep(0.0, 0.12, height) * (1.0 - smoothstep(0.7, 1.0, height));
	float gaps = 0.72 + 0.27 * smoothstep(-0.6, 0.75, folds);
	vec3 shade = mix(vec3(0.07, 0.42, 0.37), vec3(0.34, 0.79, 0.63), air * 0.36);
	ALBEDO = mix(shade, vec3(0.87, 1.0, 0.97), ridge * 0.91);
	ALPHA = (air * 0.62 + ridge * 0.38) * envelope * gaps;
}
