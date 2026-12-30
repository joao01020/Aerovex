extends CanvasLayer

var background: ColorRect
var signature_requested: bool = false
var status_label: Label
var network_globe: Control
var progress_bar: ProgressBar
var loading_snake: ColorRect


func _ready() -> void:
    layer = 1000
    process_mode = Node.PROCESS_MODE_ALWAYS

    background = ColorRect.new()
    background.color = Color("#101416")
    background.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )
    add_child(background)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )
    background.add_child(center)

    var content := VBoxContainer.new()
    content.custom_minimum_size.x = 320.0
    content.add_theme_constant_override("separation", 18)
    center.add_child(content)

    var title := Label.new()
    title.text = "CARREGANDO"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 26)
    content.add_child(title)

    status_label = Label.new()
    status_label.text = "Preparando o mundo..."
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    content.add_child(status_label)

    progress_bar = ProgressBar.new()
    progress_bar.max_value = 100.0
    progress_bar.custom_minimum_size.y = 8.0
    progress_bar.show_percentage = false

    # Gray loading track.
    var progress_track := StyleBoxFlat.new()
    progress_track.bg_color = Color("#62676a")
    progress_track.set_corner_radius_all(4)

    # Hacker green progressive fill.

    progress_bar.add_theme_stylebox_override(
        "background",
        progress_track
    )

    progress_bar.add_theme_stylebox_override(
        "fill",
        StyleBoxEmpty.new()
    )

    progress_bar.clip_contents = true

    loading_snake = ColorRect.new()
    loading_snake.name = "LoadingSnake"

    loading_snake.color = Color.WHITE

    loading_snake.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var snake_material := ShaderMaterial.new()

    snake_material.shader = preload(
        "res://shaders/ui/loading_snake.gdshader"
    )

    loading_snake.material = snake_material

    progress_bar.add_child(loading_snake)

    loading_snake.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    content.add_child(progress_bar)

    network_globe = preload(
        "res://scripts/core/startup/global_network_globe.gd"
    ).new()

    network_globe.name = "GlobalNetworkGlobe"

    content.add_child(network_globe)
    content.move_child(network_globe, 0)

    network_globe.connect(
        "visual_progress_changed",
        _on_visual_progress
    )


func update_progress(value: float, message: String) -> void:
    var target := clampf(value, 0.0, 100.0)

    status_label.text = message

    if is_instance_valid(network_globe):
        network_globe.call(
            "set_loading_progress",
            target
        )
    else:
        _on_visual_progress(target)


func _on_visual_progress(value: float) -> void:
    progress_bar.value = maxf(
        progress_bar.value,
        clampf(value, 0.0, 100.0)
    )


    if progress_bar.value >= 95.0 and not signature_requested:
        var startup_audio := get_node_or_null(
            "/root/GameStartupAudio"
        )

        if startup_audio != null:
            signature_requested = true

            startup_audio.call(
                "notify_loading_progress",
                progress_bar.value
            )


func wait_for_visual_progress(
    value: float,
    timeout_ms: int = 2500
) -> void:
    var deadline := Time.get_ticks_msec() + timeout_ms

    while progress_bar.value < value - 0.05:
        if Time.get_ticks_msec() >= deadline:
            break

        await get_tree().process_frame


# Final loading presentation.
func finish_loading(cinematic: bool = true) -> void:
    if progress_bar.value < 95.0:
        update_progress(
            95.0,
            "Finalizando inicialização..."
        )

    if cinematic:
        await wait_for_visual_progress(95.0)
        await RenderingServer.frame_post_draw

        var visual_start: float = 0.0

        if is_instance_valid(network_globe):
            visual_start = float(
                network_globe.get("visual_progress")
            )

        var finalize := create_tween()

        finalize.set_pause_mode(
            Tween.TWEEN_PAUSE_PROCESS
        )

        finalize.set_ignore_time_scale(true)

        finalize.tween_method(
            func(value: float) -> void:
                progress_bar.value = value

                if is_instance_valid(network_globe):
                    network_globe.call(
                        "set_loading_progress",
                        value
                    )

                    var ratio := clampf(
                        (value - 95.0) / 5.0,
                        0.0,
                        1.0
                    )

                    var visual := lerpf(
                        visual_start,
                        1.0,
                        ratio
                    )

                    network_globe.set(
                        "visual_progress",
                        maxf(
                            visual,
                            float(network_globe.get("visual_progress"))
                        )
                    ),

            95.0,
            99.9,
            0.75

        ).set_trans(
            Tween.TRANS_SINE
        ).set_ease(
            Tween.EASE_IN_OUT
        )

        await finalize.finished

    _on_visual_progress(95.0)

    # Complete the eye exactly at 100%.
    update_progress(
        100.0,
        "Inicialização concluída"
    )

    await RenderingServer.frame_post_draw

    if not cinematic:
        return

    # Keep the completed eye visible for three seconds.
    await get_tree().create_timer(
        2.45,
        true,
        false,
        true
    ).timeout

    if is_instance_valid(network_globe):
        await network_globe.call("play_final_blink")

        # Fade only the loading labels/track; keep the eye's center fixed.
        # Do not remove controls from the VBox during this transition.
        var labels := create_tween()
        labels.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
        labels.set_ignore_time_scale(true)
        labels.set_parallel(true)
        for child in network_globe.get_parent().get_children():
            if child is Control and child != network_globe:
                labels.tween_property(child, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE)

        await network_globe.call("play_final_malware")

    # Reveal the world smoothly.
    var fade := create_tween()

    fade.set_pause_mode(
        Tween.TWEEN_PAUSE_PROCESS
    )

    fade.set_ignore_time_scale(true)

    fade.tween_property(
        background,
        "modulate:a",
        0.0,
        0.8
    ).set_trans(
        Tween.TRANS_SINE
    ).set_ease(
        Tween.EASE_IN_OUT
    )

    if is_instance_valid(network_globe):
        var malware := network_globe.get_node_or_null("MalwareSymbol")
        if malware != null:
            fade.parallel().tween_property(
                malware, "dissolve", 1.0, 0.8
            ).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

    await fade.finished


