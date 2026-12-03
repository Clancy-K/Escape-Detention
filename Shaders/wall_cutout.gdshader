shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Global uniforms updated every frame by PlayerController
global uniform vec3 player_world_pos;
global uniform float cutout_radius; // Screen-space radius (e.g. 0.14)
global uniform float cutout_softness; // Edge feathering (e.g. 0.05)

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;

// 4x4 Bayer matrix for clean screen-door transparency (no sorting issues)
float bayer4x4(vec2 pos) {
	int x = int(mod(pos.x, 4.0));
	int y = int(mod(pos.y, 4.0));
	int index = y * 4 + x;
	const float matrix[16] = float[16](
		0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
		12.0/16.0, 4.0/16.0, 14.0/16.0,  6.0/16.0,
		3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
		15.0/16.0, 7.0/16.0, 13.0/16.0,  5.0/16.0
	);
	return matrix[index];
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV) * albedo_color;
	ALBEDO = tex.rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;

	// Convert player world position to View Space, then Clip/Screen UV
	vec4 player_view = VIEW_MATRIX * vec4(player_world_pos, 1.0);
	vec4 player_clip = PROJECTION_MATRIX * player_view;
	vec2 player_screen_uv = (player_clip.xy / player_clip.w) * 0.5 + 0.5;

	// Aspect-corrected 2D screen distance from this pixel to the player
	float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	vec2 diff = SCREEN_UV - player_screen_uv;
	diff.x *= aspect;
	float dist = length(diff);

	// View-space Z is negative in front of the camera:
	// Higher (less negative) VERTEX.z means this wall pixel is closer to the camera than the player
	float pixel_depth = -VERTEX.z;
	float player_depth = -player_view.z;

	if (pixel_depth < player_depth - 0.15) {
		float fade = smoothstep(cutout_radius - cutout_softness, cutout_radius + cutout_softness, dist);
		if (fade < bayer4x4(FRAGCOORD.xy)) {
			discard;
		}
	}
}