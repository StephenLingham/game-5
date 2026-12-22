shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

varying flat int shape;

void vertex() {
	shape = int(round(INSTANCE_CUSTOM.r * 8.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 a = abs(p);
	float edge;
	if (shape == 0) { // Diamond
		edge = a.x + 1.55 * a.y;
	} else if (shape == 1) { // Four-point star
		edge = sqrt(a.x) + sqrt(a.y);
	} else if (shape == 2) { // Flame petal
		float width = max(0.09, (1.0 - a.x) * (0.78 - p.x * 0.26));
		edge = max(a.x, abs(p.y + 0.25 * p.x * p.x) / width);
	} else if (shape == 3) { // Cut ice
		edge = max(a.x, abs(p.y + 0.22 * p.x) * 1.48 + a.x * 0.48);
	} else if (shape == 4) { // Snowflake
		float radius = length(p);
		float branch = abs(sin(atan(p.y, p.x + 0.00001) * 3.0)) * radius;
		edge = max(radius, branch * 8.0);
	} else if (shape == 5) { // Tapered streak
		edge = max(a.x, a.y / max(0.16, 0.83 - p.x * 0.58));
	} else if (shape == 6) { // Hollow rune
		float diamond = a.x + a.y;
		edge = min(abs(diamond - 0.72) * 7.5, diamond * 3.6);
	} else { // Windblown leaf
		edge = a.x + abs(p.y - 0.36 * p.x * p.x) * 1.68;
	}
	float ink = 1.0 - smoothstep(0.74, 0.99, edge);
	float core = (1.0 - smoothstep(0.10, 0.58, edge)) * ink;
	float glow = 1.0 - smoothstep(0.10, 0.94, length(p));
	vec3 color = mix(COLOR.rgb * 0.72, mix(COLOR.rgb, vec3(1.0), 0.65), core);
	ALPHA = ink * COLOR.a;
	// The colored silhouette holds up on pale floors, with an additive halo around it.
	ALBEDO = color * ALPHA + COLOR.rgb * (glow * 0.28 + core * 0.13) * COLOR.a;
}
