shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.0;

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float edge = 1.0 - smoothstep(0.27, 0.54, across);
	float filament = 1.0 - smoothstep(0.10, 0.26, across);
	float halo = 1.0 - smoothstep(0.28, 1.0, across);
	ALPHA = edge * strength;
	ALBEDO = mix(tint.rgb * 0.46, vec3(1.0, 0.98, 0.89), filament) * ALPHA;
	ALBEDO += tint.rgb * halo * strength * 0.31;
}
