shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.7, 0.3, 1.0, 1.0);
uniform int style = 0;
uniform float age = 0.0;
uniform float strength = 1.0;

float line_mask(float distance, float width) {
	float aa = max(0.003, min(fwidth(distance), width * 1.4));
	return 1.0 - smoothstep(width, width + aa, abs(distance));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float marks = 0.0;
	float glow = 0.0;
	float backing = 0.0;
	if (style == 0) { // Sustained field
		float sectors = abs(fract(a * (12.0 / TAU) - age * 0.28) - 0.5);
		float steps = abs(fract(a * (48.0 / TAU)) - 0.5);
		float outer = line_mask(r - 0.978, 0.008);
		float ticks = (1.0 - smoothstep(0.14, 0.23, steps)) *
			smoothstep(0.91, 0.92, r) * (1.0 - smoothstep(0.952, 0.96, r));
		float diamonds = line_mask(sectors * 1.55 + abs(r - 0.823) * 4.1 - 0.27, 0.035);
		float petals = 0.43 + 0.18 * cos(a * 6.0 + age * 1.45);
		marks = max(max(outer, ticks * 0.75), max(diamonds, line_mask(r - petals, 0.008) * 0.6));
		backing = (1.0 - smoothstep(0.21, 0.99, r)) * 0.24
			+ (1.0 - smoothstep(0.0, 0.065, abs(r - 0.94))) * 0.30;
		glow = (1.0 - smoothstep(0.0, 0.035, abs(r - 0.97))) * 0.58;
	} else if (style == 1) { // Outgoing pressure wave
		float cracks = smoothstep(-0.75, 0.45, cos(a * 9.0 - age * 1.7)) * 0.4 + 0.6;
		marks = (line_mask(r - 0.914, 0.018) + line_mask(r - 0.817, 0.010) * 0.58) * cracks;
		glow = (1.0 - smoothstep(0.0, 0.086, abs(r - 0.9))) * 0.76;
		backing = (1.0 - smoothstep(0.0, 0.11, abs(r - 0.905))) * 0.56;
	} else if (style == 2) { // Radial frost splinters
		float rays = abs(fract(a * (12.0 / TAU)) - 0.5);
		float taper = max(0.018, (1.0 - r) * 0.27);
		float length_variation = cos(floor(a * (12.0 / TAU)) * 9.6) * 0.072;
		marks = (1.0 - smoothstep(taper, taper + 0.033, rays)) *
			smoothstep(0.23, 0.72 + length_variation, r) *
			(1.0 - smoothstep(0.88 + length_variation, 0.98 + length_variation, r));
		glow = marks * 0.6;
	} else { // Charge orbit and its moving bead
		float arc = fract(a / TAU - age);
		float bead = (1.0 - smoothstep(0.0, 0.055, arc)) * line_mask(r - 0.86, 0.037);
		float comet = (1.0 - smoothstep(0.004, 0.23, arc)) * line_mask(r - 0.86, 0.018);
		marks = max(bead, max(comet * 0.85, line_mask(r - 0.86, 0.01) * 0.33));
		glow = (1.0 - smoothstep(0.0, 0.068, abs(r - 0.86))) * (0.18 + comet * 0.45);
	}
	float alpha = max(marks, max(glow * 0.58, backing));
	vec3 ink = mix(tint.rgb * 0.40, tint.rgb, smoothstep(0.13, 0.83, marks));
	ALBEDO = mix(ink, vec3(1.0), marks * 0.44);
	ALPHA = clamp(alpha * strength, 0.0, 1.0);
}
