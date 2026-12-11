shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

group_uniforms Checkerboard;
/** Base color for the lighter checkerboard tiles. */
uniform vec4 tile_color_a : source_color = vec4(0.85, 0.83, 0.78, 1.0);
/** Base color for the darker checkerboard tiles. */
uniform vec4 tile_color_b : source_color = vec4(0.25, 0.23, 0.20, 1.0);
/** Color of the grout lines between tiles. */
uniform vec4 grout_color : source_color = vec4(0.36, 0.34, 0.32, 1.0);
/**
 * Physical tile dimensions in [b]meters[/b].
 * [code]X[/code] = world X axis, [code]Y[/code] = world Z axis.
 */
uniform vec2 tile_size = vec2(0.5, 0.5);
/** Width of the grout lines in meters. */
uniform float grout_width_m = 0.002;
/** Surface roughness of the tiles (grout is always 1.0). */
uniform float roughness_value : hint_range(0.0, 1.0) = 0.65;

group_uniforms Clear_Coat;
/** Strength of the clear coat reflection layer on tiles (0 = none, 1 = full). */
uniform float clearcoat_value : hint_range(0.0, 1.0) = 0.45;
/** Smoothness/roughness of the clear coat layer (0 = mirror-sharp, 1 = diffuse). */
uniform float clearcoat_roughness : hint_range(0.0, 1.0) = 0.12;

group_uniforms Tile_Variation;
/** Choose [b]Smooth[/b] for interpolated grain or [b]Blocky[/b] for un-interpolated grid cells. */
uniform int grain_mode : hint_enum("Smooth", "Blocky") = 0;
/** Intensity of the surface grain. */
uniform float noise_strength : hint_range(0.0, 0.2) = 0.025;
/** Scale of the surface grain. Higher values produce finer grain. */
uniform float noise_frequency = 140.0;
/** Subtle brightness variation applied per individual tile. */
uniform float tile_brightness_jitter : hint_range(0.0, 0.3) = 0.03;

group_uniforms Speckles.Palette;
/** Speckle slot 1 — medium flecks on [b]both[/b] tiles (default: deep charcoal). */
uniform vec4 speckle_color_1 : source_color = vec4(0.14, 0.13, 0.12, 1.0);
/** Speckle slot 2 — large flecks on [b]dark[/b] tiles (default: warm ivory). */
uniform vec4 speckle_color_2 : source_color = vec4(0.88, 0.86, 0.80, 1.0);
/** Speckle slot 3 — small flecks on [b]dark[/b] tiles, large on [b]light[/b] (default: muted terracotta). */
uniform vec4 speckle_color_3 : source_color = vec4(0.56, 0.36, 0.28, 1.0);
/** Speckle slot 4 — small flecks on [b]dark[/b] tiles (default: cool slate gray). */
uniform vec4 speckle_color_4 : source_color = vec4(0.45, 0.47, 0.49, 1.0);
/** Speckle slot 5 — small flecks on [b]light[/b] tiles (default: warm tan/ochre). */
uniform vec4 speckle_color_5 : source_color = vec4(0.75, 0.68, 0.54, 1.0);
/** Speckle slot 6 — small flecks on [b]light[/b] tiles (default: warm taupe). */
uniform vec4 speckle_color_6 : source_color = vec4(0.62, 0.59, 0.54, 1.0);

group_uniforms Speckles.Frequencies;
/** Noise scale for small speckles. Higher values create smaller spots. */
uniform float speckle_freq_small = 110.0;
/** Noise scale for medium speckles. Higher values create smaller spots. */
uniform float speckle_freq_medium = 50.0;
/** Noise scale for large speckles. Higher values create smaller spots. */
uniform float speckle_freq_large = 20.0;

group_uniforms Speckles.Dark_Tile_Thresholds;
/** Coverage of medium [code]speckle_color_1[/code] flecks on dark tiles (0 = none, 1 = full). */
uniform float dark_speckle_1_threshold : hint_range(0.0, 1.0) = 0.16;
/** Coverage of large [code]speckle_color_2[/code] flecks on dark tiles (0 = none, 1 = full). */
uniform float dark_speckle_2_threshold : hint_range(0.0, 1.0) = 0.06;
/** Coverage of small [code]speckle_color_3[/code] flecks on dark tiles (0 = none, 1 = full). */
uniform float dark_speckle_3_threshold : hint_range(0.0, 1.0) = 0.14;
/** Coverage of small [code]speckle_color_4[/code] flecks on dark tiles (0 = none, 1 = full). */
uniform float dark_speckle_4_threshold : hint_range(0.0, 1.0) = 0.12;

group_uniforms Speckles.Light_Tile_Thresholds;
/** Coverage of medium [code]speckle_color_1[/code] flecks on light tiles (0 = none, 1 = full). */
uniform float light_speckle_1_threshold : hint_range(0.0, 1.0) = 0.10;
/** Coverage of large [code]speckle_color_3[/code] flecks on light tiles (0 = none, 1 = full). */
uniform float light_speckle_3_threshold : hint_range(0.0, 1.0) = 0.05;
/** Coverage of small [code]speckle_color_5[/code] flecks on light tiles (0 = none, 1 = full). */
uniform float light_speckle_5_threshold : hint_range(0.0, 1.0) = 0.12;
/** Coverage of small [code]speckle_color_6[/code] flecks on light tiles (0 = none, 1 = full). */
uniform float light_speckle_6_threshold : hint_range(0.0, 1.0) = 0.10;
group_uniforms;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Smooth value noise: interpolates between hashed lattice points,
// so spots come out as blobs instead of single pixels.
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f); // smoothstep
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz / tile_size;
	vec2 cell = floor(uv);
	vec2 f = fract(uv);

	// --- Grout ---
	vec2 grout_frac = vec2(grout_width_m) / tile_size;
	vec2 edge = min(f, 1.0 - f);
	vec2 aa = max(fwidth(edge), vec2(0.01) / tile_size);
	vec2 grout_axis = 1.0 - smoothstep(grout_frac, grout_frac + aa, edge);
	float grout = max(grout_axis.x, grout_axis.y);

	// --- Checkerboard base ---
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 tile_col = mix(tile_color_a.rgb, tile_color_b.rgb, checker);

	// --- Per-tile brightness jitter ---
	float tile_hash = hash21(cell);
	tile_col *= 1.0 + (tile_hash - 0.5) * tile_brightness_jitter;

	// --- Surface grain (Smooth vs Blocky) ---
	float n = (grain_mode == 0)
		? value_noise(world_pos.xz * noise_frequency)
		: hash21(floor(world_pos.xz * noise_frequency));
	tile_col += (n - 0.5) * noise_strength;

	// --- Speckles ---
	// Sample three noise fields at different scales
	float s_small  = value_noise(world_pos.xz * speckle_freq_small);
	float s_medium = value_noise(world_pos.xz * speckle_freq_medium);
	float s_large  = value_noise(world_pos.xz * speckle_freq_large);

	// Each color uses a noise field + threshold.
	// "1.0 - threshold" means: only the top X% of noise values trigger the color.
	if (checker > 0.5) {
		// Dark tiles
		float mask_1 = step(1.0 - dark_speckle_1_threshold, s_medium);
		float mask_3 = step(1.0 - dark_speckle_3_threshold, s_small);
		float mask_4 = step(1.0 - dark_speckle_4_threshold, s_small);
		float mask_2 = step(1.0 - dark_speckle_2_threshold, s_large);

		tile_col = mix(tile_col, speckle_color_1.rgb, mask_1);
		tile_col = mix(tile_col, speckle_color_3.rgb, mask_3);
		tile_col = mix(tile_col, speckle_color_4.rgb, mask_4);
		tile_col = mix(tile_col, speckle_color_2.rgb, mask_2);
	} else {
		// Light tiles
		float mask_1 = step(1.0 - light_speckle_1_threshold, s_medium);
		float mask_5 = step(1.0 - light_speckle_5_threshold, s_small);
		float mask_6 = step(1.0 - light_speckle_6_threshold, s_small);
		float mask_3 = step(1.0 - light_speckle_3_threshold, s_large);

		tile_col = mix(tile_col, speckle_color_1.rgb, mask_1);
		tile_col = mix(tile_col, speckle_color_5.rgb, mask_5);
		tile_col = mix(tile_col, speckle_color_6.rgb, mask_6);
		tile_col = mix(tile_col, speckle_color_3.rgb, mask_3);
	}

	// --- Combine with grout ---
	vec3 final_color = mix(tile_col, grout_color.rgb, grout);

	ALBEDO = final_color;
	ROUGHNESS = mix(roughness_value, 1.0, grout);
	METALLIC = 0.0;
	CLEARCOAT = clearcoat_value * (1.0 - grout);
	CLEARCOAT_ROUGHNESS = clearcoat_roughness;
}