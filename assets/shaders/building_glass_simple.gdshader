shader_type spatial;
render_mode unshaded;

uniform float daylight : hint_range(0.0, 1.0) = 1.0;

uniform vec4 sky_color : source_color;
uniform vec4 horizon_color : source_color;

uniform int window_activity_bits[11];

void fragment() {
    vec3 night_color = vec3(0.035, 0.055, 0.075);
    vec3 day_color = vec3(0.12, 0.22, 0.30);

    ALBEDO = mix(night_color, day_color, daylight);
}
