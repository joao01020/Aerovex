shader_type spatial;

render_mode unshaded, cull_disabled, shadows_disabled,
    blend_mix, depth_draw_never, fog_disabled;

uniform sampler2D cloud_texture : filter_linear_mipmap;
uniform vec4 cloud_color : source_color = vec4(1.0);
uniform float cloud_opacity = 0.40;

void vertex() {
    MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
        vec4(normalize(INV_VIEW_MATRIX[0].xyz), 0.0),
        vec4(normalize(INV_VIEW_MATRIX[1].xyz), 0.0),
        vec4(normalize(INV_VIEW_MATRIX[2].xyz), 0.0),
        MODEL_MATRIX[3]
    );
}

void fragment() {
    float density = texture(cloud_texture, UV).a;

    ALBEDO = cloud_color.rgb;
    ALPHA = density * cloud_opacity;
}
