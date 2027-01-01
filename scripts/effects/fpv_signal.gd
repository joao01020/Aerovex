extends CanvasLayer

const AerovexFeatures = preload(
    "res://scripts/core/config/feature_flags.gd"
)

const InterferenceShader = preload(
    "res://assets/shaders/fpv_interference.gdshader"
)

var overlay: ColorRect
var shader_material: ShaderMaterial
var aircraft: Node3D

var telemetry: Node

var radio_interference_enabled := (
    AerovexFeatures.enabled("drone-radio-simulation")
    and AerovexFeatures.enabled("drone-fpv-interference")
)


func _ready() -> void:
    layer = -1

    telemetry = get_parent().get_node_or_null(
        "Telemetry"
    )


    aircraft = get_parent().get_node_or_null(
        "Drone"
    )

    overlay = ColorRect.new()
    add_child(overlay)

    overlay.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

    shader_material = ShaderMaterial.new()
    shader_material.shader = InterferenceShader

    overlay.material = shader_material
    overlay.hide()

func _process(_delta: float) -> void:
    if not is_instance_valid(aircraft):
        return

    var camera := get_viewport().get_camera_3d()

    if not is_instance_valid(camera):
        overlay.hide()
        return

    if camera.name != "FPVCamera":
        overlay.hide()
        return

    var integrity: float = aircraft.call(
        "get_integrity"
    )

    var shake: float = aircraft.call(
        "get_camera_shake"
    )

    var interference := clampf(
        (60.0 - integrity) / 60.0
        + shake * 0.4,
        0.0,
        1.0
    )

    if radio_interference_enabled:
        if is_instance_valid(telemetry):
            var radio = telemetry.get("radio_signal")

            if radio != null:
                var video := float(
                    radio.get("video_quality")
                )

                var radio_noise := (
                    1.0 - smoothstep(
                        0.0, 40.0, video
                    )
                ) * 0.75

                interference = maxf(
                    interference,
                    radio_noise
                )

    overlay.visible = interference > 0.01

    shader_material.set_shader_parameter(
        "interference",
        interference
    )
