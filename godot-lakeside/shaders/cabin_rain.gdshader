shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never;

uniform sampler2D drop_texture : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool streak = false;
uniform mat4 world_to_cabin;
uniform vec3 shelter_half_size;
varying vec3 cabin_pos;

void vertex() {
	// Keep streaks vertical, but let spray and fog face the camera.
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float scale = length(MODEL_MATRIX[0].xyz);
	if (streak) {
		up = vec3(0.0, 1.0, 0.0);
		right = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
		scale = step(0.0001, scale);
	}
	vec3 world = MODEL_MATRIX[3].xyz + (right * VERTEX.x + up * VERTEX.y) * scale;
	cabin_pos = (world_to_cabin * vec4(world, 1.0)).xyz;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	// A particle center can miss the collider while its quad crosses the wall.
	if (all(lessThan(abs(cabin_pos), shelter_half_size))) {
		discard;
	}
	vec4 drop = texture(drop_texture, UV) * tint;
	if (!streak) {
		drop *= COLOR;
	}
	ALBEDO = drop.rgb;
	ALPHA = drop.a;
}
