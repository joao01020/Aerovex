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
        55.0, 95.0,
        distance_to_camera
    );
}

void fragment() {

    vec2 p = (UV - vec2(0.5)) * 2.0;

    float radius = length(p);

    float contact = 1.0 - smoothstep(
        0.06, 0.98,
        radius
    );

    ALBEDO = vec3(0.012, 0.017, 0.025);

    ALPHA =
        contact
        * COLOR.a
        * distance_fade;
}
