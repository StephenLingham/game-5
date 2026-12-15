shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform float age = 0.0;
uniform bool arcane = false;
uniform vec4 tint : source_color = vec4(0.65, 0.24, 1.0, 1.0);

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float longitudinal = UV.y * 13.0 - age * 18.0;
	float fold = sin(TAU * UV.x * 5.0 + longitudinal + sin(longitudinal * 0.7) * 1.4);
	float veins = sin(TAU * UV.x * 8.0 - UV.y * 11.0 + age * 12.0 + fold * 1.5);
	float heat = clamp(facing * 0.83 + fold * 0.20 + veins * 0.09, 0.0, 1.0);
	vec3 ember = vec3(0.85, 0.12, 0.022);
	vec3 flame = vec3(1.0, 0.53, 0.065);
	vec3 center = vec3(1.0, 0.99, 0.78);
	if (arcane) {
		ember = tint.rgb * 0.47;
		flame = tint.rgb;
		center = vec3(1.0, 0.92, 1.0);
		heat = clamp(facing * 0.92 + veins * 0.12 + fold * 0.08, 0.0, 1.0);
	}
	ALBEDO = mix(mix(ember, flame, smoothstep(0.02, 0.55, heat)), center, smoothstep(0.43, 0.9, heat));
}
