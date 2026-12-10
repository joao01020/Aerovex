shader_type canvas_item;
render_mode unshaded;

void fragment() {
    vec4 source = texture(TEXTURE, UV);

    float distance_to_center = length(
        UV - vec2(0.5)
    );

    float mask = 1.0 - smoothstep(
        0.485,
        0.495,
        distance_to_center
    );

    COLOR = vec4(
        source.rgb,
        source.a * mask
    );
}
