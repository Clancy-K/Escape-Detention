shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

group_uniforms Ceiling_Grid;
/** Primary acoustic ceiling tile color. */
uniform vec4 tile_color_a : source_color = vec4(0.87, 0.86, 0.83, 1.0);
/** Secondary acoustic tile color for subtle per-tile variation. */
uniform vec4 tile_color_b : source_color = vec4(0.81, 0.80, 0.77, 1.0);
/** Color of the suspended T-bar metal grid. */
uniform vec4 tbar_color : source_color = vec4(0.76, 0.76, 0.74, 1.0);
/** Use [b]World[/b] for seamless across rooms/halls, or [b]Local[/b] to anchor grid per room mesh. */
uniform int grid_space : hint_enum("World", "Local") = 0;
/** Shift the entire tile grid in meters ([code]X[/code] = X axis, [code]Y[/code] = Z axis). */
uniform vec2 tile_offset_m = vec2(0.0, 0.0);
/**
 * Ceiling tile size in world units (meters).
 * [code]X[/code] = world X axis, [code]Y[/code] = world Z axis.
 */
uniform vec2 tile_size = vec2(1.0, 1.0);
/** Width of the T-bar grid runner in meters. */
uniform float tbar_width_m = 0.025;
/** Base roughness of acoustic tiles (0 = glossy, 1 = matte). */
uniform float tile_roughness : hint_range(0.0, 1.0) = 0.92;
/** Roughness of the metal T-bar grid. */
uniform float tbar_roughness : hint_range(0.0, 1.0) = 0.42;
/** Metallic factor of the T-bar grid. */
uniform float tbar_metallic : hint_range(0.0, 1.0) = 0.65;

group_uniforms Acoustic_Texture;
/** Choose [b]Smooth[/b] for natural acoustic mottling or [b]Blocky[/b] for grid grain. */
uniform int grain_mode : hint_enum("Smooth", "Blocky") = 0;
/** Strength of the acoustic surface grain. */
uniform float noise_strength : hint_range(0.0, 0.2) = 0.035;
/** Scale of the acoustic grain. Higher values make finer texture. */
uniform float noise_frequency = 75.0;

group_uniforms Light_Fixtures;
/** Enable or disable emissive ceiling light panels. */
uniform bool lights_enabled = true;
/** Fixture repeat spacing measured in [b]tiles[/b]. */
uniform vec2 light_spacing_tiles = vec2(4.0, 4.0);
/** Fixture starting offset measured in [b]tiles[/b]. */
uniform vec2 light_offset_tiles = vec2(1.0, 1.0);
/** Number of tiles each fixture spans ([code]X[/code] = X tiles, [code]Y[/code] = Z tiles). */
uniform ivec2 light_span_tiles = ivec2(2, 2);
/** Fraction of each fixture tile filled by the glowing diffuser (0.1 to 0.96). */
uniform vec2 light_lens_fill = vec2(0.88, 0.88);
/** Color of the ceiling light diffuser. */
uniform vec4 light_color : source_color = vec4(1.0, 0.97, 0.89, 1.0);
/** Emissive brightness of the light panels. */
uniform float light_energy : hint_range(0.0, 16.0) = 3.2;
group_uniforms;

varying vec3 world_pos;
varying vec3 local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 coord_xz = (grid_space == 0) ? world_pos.xz : local_pos.xz;
	vec2 shifted_xz = coord_xz - tile_offset_m;

	vec2 uv = shifted_xz / tile_size;
	vec2 cell = floor(uv);
	vec2 f = fract(uv);

	// Distance to nearest tile edge in normalized tile fraction
	vec2 half_bar = (vec2(tbar_width_m) * 0.5) / tile_size;
	vec2 edge_dist = min(f, 1.0 - f);
	vec2 aa = max(fwidth(edge_dist), vec2(0.005));

	// T-bar mask (1.0 on the T-bar runner, 0.0 on recessed tiles)
	vec2 bar_axis = 1.0 - smoothstep(half_bar - aa * 0.5, half_bar + aa * 0.5, edge_dist);
	float tbar = max(bar_axis.x, bar_axis.y);

	// Subtle lip shadow right next to the T-bar so tiles look recessed
	vec2 lip_axis = (1.0 - smoothstep(half_bar * 2.2, half_bar * 2.2 + aa * 2.0, edge_dist)) * (1.0 - bar_axis);
	float recess_shade = max(lip_axis.x, lip_axis.y) * 0.14;

	// Per-tile subtle variation
	float tile_rnd = hash21(cell);
	vec3 tile_col = mix(tile_color_a.rgb, tile_color_b.rgb, step(0.5, tile_rnd));
	tile_col *= 1.0 - recess_shade;

	// Acoustic grain (slight stretch on one axis mimics mineral fiber mottling)
	vec2 grain_coord = shifted_xz * vec2(noise_frequency, noise_frequency * 1.25);
	float n = (grain_mode == 0)
		? value_noise(grain_coord)
		: hash21(floor(grain_coord));
	tile_col += (n - 0.5) * noise_strength;

	// Light fixture diffuser mask aligned to tile grid
	float light_mask = 0.0;
	if (lights_enabled) {
		vec2 span = max(vec2(light_span_tiles), vec2(1.0));
		vec2 local_cell = mod(cell - light_offset_tiles, light_spacing_tiles);
		float in_fixture = step(0.0, local_cell.x) * step(local_cell.x, span.x - 0.001)
		                 * step(0.0, local_cell.y) * step(local_cell.y, span.y - 0.001);

		vec2 half_lens = clamp(light_lens_fill * 0.5, vec2(0.05), vec2(0.48));
		vec2 d = abs(f - 0.5);
		float lx = 1.0 - smoothstep(half_lens.x - 0.02, half_lens.x, d.x);
		float ly = 1.0 - smoothstep(half_lens.y - 0.02, half_lens.y, d.y);

		light_mask = in_fixture * lx * ly * (1.0 - tbar);
	}

	vec3 col = mix(tile_col, tbar_color.rgb, tbar);
	col = mix(col, light_color.rgb, light_mask);

	ALBEDO = col;
	ROUGHNESS = mix(mix(tile_roughness, tbar_roughness, tbar), 0.25, light_mask);
	METALLIC = mix(tbar_metallic * tbar, 0.0, light_mask);
	EMISSION = light_color.rgb * light_mask * light_energy;
}