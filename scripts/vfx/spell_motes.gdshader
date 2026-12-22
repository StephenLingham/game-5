shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform float age = 0.0;
uniform float phase = 0.0;
uniform bool inward = false;

varying vec3 mote_color;
varying float opacity;

void vertex() {
	float seed = UV2.x;
	float index = UV2.y;
	float scale = length(MODEL_MATRIX[0].xyz);
	vec3 center;
	float size;
	float angle;
	if (inward) {
		float life = fract(seed + (age + phase) * (0.64 + fract(index * 0.25) * 0.24));
		angle = index * 2.39996 + life * (4.3 + fract(index / 3.0) * 1.32);
		float radius = mix(1.22, 0.33, life) * (0.82 + seed * 0.18);
		float bearing = angle + 1.5708;
		vec3 offset = vec3(cos(angle) * radius, sin(angle) * radius * 0.82, 0.04);
		center = MODELVIEW_MATRIX[3].xyz + offset * scale;
		size = mix(0.20, 0.10, life) * (0.82 + seed * 0.30);
		angle = bearing;
		mote_color = mix(vec3(0.61, 0.24, 1.0), vec3(0.81, 0.47, 1.0), seed);
		opacity = sin(life * PI) * (0.48 + seed * 0.38);
	} else {
		float life = fract(seed + (age + phase) * (1.9 + fract(index * 0.38197) * 1.8));
		angle = index * 2.39996 + (age + phase) * (10.0 + seed * 6.3);
		bool hot = index < 5.0;
		float depth = fract(index * 0.33911);
		float drift = hot ? mix(0.032, 0.120, life) : mix(0.065, 0.35, life) * (0.69 + seed * 0.42);
		float along = mix(-0.25, 0.12, depth) + life * (hot ? 0.14 : 0.41);
		center = (MODELVIEW_MATRIX * vec4(cos(angle) * drift, sin(angle) * drift, along, 1.0)).xyz;
		size = (hot ? mix(0.35, 0.21, life) : mix(0.28, 0.10, life)) * (0.78 + seed * 0.34);
		vec3 ember = mix(vec3(1.0, 0.22, 0.025), vec3(1.0, 0.56, 0.064), seed);
		mote_color = hot ? vec3(1.0, 0.62, 0.17) : ember;
		opacity = smoothstep(0.0, 0.13, life) * (1.0 - smoothstep(0.51, 1.0, life)) * (hot ? 0.67 : 0.79);
		if (index < 1.0) {
			center = MODELVIEW_MATRIX[3].xyz;
			size = 1.44;
			mote_color = vec3(1.0, 0.30, 0.045);
			opacity = 0.24;
		}
	}
	vec2 spin = vec2(cos(angle), sin(angle));
	vec2 corner = VERTEX.xy * vec2(inward ? 1.22 : 1.10, 1.0);
	VERTEX = center + vec3(dot(corner, vec2(spin.x, -spin.y)), dot(corner, spin), 0.0) * size * scale;
}

void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	float radius = length(point);
	float falloff = max(0.0, 1.0 - radius);
	float core = 1.0 - smoothstep(0.06, 0.51, radius);
	ALBEDO = mix(mote_color, inward ? vec3(0.92, 0.75, 1.0) : vec3(1.0, 0.97, 0.79), core * 0.76);
	ALPHA = (falloff * falloff * 0.63 + core * 0.37) * opacity;
}
