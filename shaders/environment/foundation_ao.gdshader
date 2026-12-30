shader_type spatial;

render_mode unshaded, blend_mix,
    depth_draw_never, cull_disabled;

varying flat float distance_fade;

void vertex() {

    float distance_to_camera = distance(
        MODEL_MATRIX[3].xyz,
        CAMERA_POSITION_WORLD
    );

    distance_fade = 1.0 - smoothstep(
        65.0, 130.0,
        distance_to_camera
    );
}

void fragment() {

    float gradient = 1.0 - smoothstep(
        0.0, 1.0, UV.y
    );

    float edge_fade =
        smoothstep(0.0, 0.035, UV.x)
        * smoothstep(0.0, 0.035, 1.0 - UV.x);

    ALBEDO = vec3(0.018, 0.021, 0.025);

    ALPHA =
        gradient
        * edge_fade
        * COLOR.a
        * distance_fade;
}
