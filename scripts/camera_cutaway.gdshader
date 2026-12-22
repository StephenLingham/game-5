shader_type spatial;

global uniform vec4 campaign_camera_eye;
global uniform vec3 campaign_camera_subject;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness = 0.85;
uniform bool glow = false;
uniform bool panel = false;

varying vec3 world_position;
varying vec3 panel_plane;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 normal = MODEL_MATRIX[2].xz;
	panel_plane = vec3(normal, dot(MODEL_MATRIX[3].xz, normal));
}

void fragment() {
	// Cut away wall fragments between the orbit camera and the mage.
	vec3 eye = campaign_camera_eye.xyz;
	vec3 to_subject = campaign_camera_subject - eye;
	float distance_to_subject = max(length(to_subject), 0.001);
	vec3 axis = to_subject / distance_to_subject;
	vec3 offset = world_position - eye;
	float depth = dot(offset, axis);
	float past_subject = dot(world_position.xz - campaign_camera_subject.xz, to_subject.xz);
	// A flat wall only blocks the mage's view when it separates the camera and mage.
	float eye_side = dot(eye.xz, panel_plane.xy) - panel_plane.z;
	float mage_side = dot(campaign_camera_subject.xz, panel_plane.xy) - panel_plane.z;
	bool can_block = !panel || eye_side * mage_side < 0.0;
	if (campaign_camera_eye.w > 0.5 && can_block && depth > 0.0 && depth < distance_to_subject && past_subject < 0.0) {
		float distance_to_axis = length(offset - axis * depth);
		float fade = smoothstep(1.05, 1.68, distance_to_axis);
		float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (fade <= dither) {
			discard;
		}
	}
	ALBEDO = glow ? vec3(0.0) : tint.rgb;
	EMISSION = glow ? tint.rgb : vec3(0.0);
	ROUGHNESS = roughness;
}
