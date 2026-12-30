shader_type canvas_item;
render_mode unshaded;

void fragment() {
    vec4 map_color = texture(TEXTURE, UV);
    float distance_from_center = length(UV - vec2(0.5));

    float mask = 1.0 - smoothstep(
        0.483,
        0.489,
        distance_from_center
    );

    COLOR = vec4(
        map_color.rgb,
        map_color.a * mask
    );
}
