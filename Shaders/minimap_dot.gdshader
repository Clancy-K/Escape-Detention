shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 dot_color : source_color = vec4(0.2, 0.8, 0.3, 1.0);
uniform float outline_width : hint_range(0.0, 0.5) = 0.1;

void fragment() {
    float distance_from_center = length(UV - vec2(0.5));

    if (distance_from_center > 0.5) {
        discard;
    }

    ALBEDO = distance_from_center > 0.5 - outline_width
        ? vec3(0.0)
        : dot_color.rgb;
}