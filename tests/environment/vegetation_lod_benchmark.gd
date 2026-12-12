extends SceneTree

const LodConfig = preload(
    "res://scripts/environment/lod/lod_config.gd"
)

const LodInstance = preload(
    "res://scripts/environment/lod/lod_instance.gd"
)

const LodManager = preload(
    "res://scripts/environment/lod/lod_manager.gd"
)

const MODEL_PATHS := [
    "res://assets/models/environment/trees/jacaranda/lod0.glb",
    "res://assets/models/environment/trees/jacaranda/lod1.glb",
    "res://assets/models/environment/trees/jacaranda/lod2.glb"
]

const TRIANGLE_COUNTS := [15000, 5000, 1000]

var world: Node3D
var camera: Camera3D
var tree_group: Node3D
var status: Label

var manager: LodManager
var config: LodConfig
var scenes: Array[PackedScene] = []

var tree_count: int = 100
var dynamic_lod: bool = true
var fixed_level: int = 0

var yaw: float = 0.0
var pitch: float = 0.0

var last_frame_usec: int = 0
var warmup: float = 0.0
var sample_elapsed: float = 0.0
var sample_frames: int = 0
var fps_min: float = INF
var fps_max: float = 0.0
var measuring: bool = false
var hud_elapsed: float = 0.0


func _initialize() -> void:
    call_deferred("setup")


func setup() -> void:
    Engine.max_fps = 0

    root.window_input.connect(_input)

    for path in MODEL_PATHS:
        var scene := load(path) as PackedScene

        if scene == null:
            push_error("Unable to load: " + path)
            quit(1)
            return

        scenes.append(scene)

    world = Node3D.new()
    root.add_child(world)

    create_environment()
    create_ground()
    create_camera()
    create_interface()

    status.add_theme_font_size_override("font_size", 18)

    yaw = camera.rotation.y
    pitch = camera.rotation.x

    config = LodConfig.new()

    manager = LodManager.new()
    world.add_child(manager)

    tree_group = Node3D.new()
    world.add_child(tree_group)

    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

    generate_trees(100)


func create_environment() -> void:
    var environment := Environment.new()

    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("#9bb5c7")

    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color.WHITE
    environment.ambient_light_energy = 0.65

    var world_environment := WorldEnvironment.new()
    world_environment.environment = environment
    world.add_child(world_environment)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-45, -30, 0)
    sun.light_energy = 1.0
    sun.shadow_enabled = false

    world.add_child(sun)


func create_ground() -> void:
    var ground := MeshInstance3D.new()
    var mesh := PlaneMesh.new()

    mesh.size = Vector2(150, 150)
    ground.mesh = mesh

    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#64834d")
    material.roughness = 1.0

    ground.material_override = material

    world.add_child(ground)


func create_camera() -> void:
    camera = Camera3D.new()
    camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    camera.position = Vector3(0, 24, 65)
    camera.far = 300.0
    camera.fov = 75.0

    world.add_child(camera)

    camera.look_at(Vector3(0, 3, 0))
    camera.current = true


func create_interface() -> void:
    var layer := CanvasLayer.new()
    world.add_child(layer)

    status = Label.new()
    status.position = Vector2(20, 20)
    status.add_theme_font_size_override("font_size", 22)
    status.add_theme_color_override("font_outline_color", Color.BLACK)
    status.add_theme_constant_override("outline_size", 6)

    layer.add_child(status)


func generate_trees(count: int) -> void:
    manager.clear_instances()

    for child in tree_group.get_children():
        tree_group.remove_child(child)
        child.queue_free()

    tree_count = count

    var columns := maxi(1, ceili(sqrt(float(count))))

    for i in range(count):
        var instance := LodInstance.new()

        if not instance.configure(scenes, config):
            instance.free()
            push_error("Unable to configure LOD instance")
            continue

        tree_group.add_child(instance)

        instance.position = Vector3(
            (float(i % columns) - float(columns - 1) / 2.0) * 9.0,
            0.0,
            (floorf(float(i) / float(columns)) - float(columns - 1) / 2.0) * 9.0
        )

        instance.scale = Vector3.ONE * 0.4
        instance.rotation.y = float(i) * 1.618

        manager.register_instance(instance)

    apply_lod_mode()


func apply_lod_mode() -> void:
    manager.enabled = dynamic_lod

    if dynamic_lod:
        manager.update_instances(camera.global_position)
    else:
        for child in tree_group.get_children():
            child.set_level(fixed_level)

    print_distribution()
    begin_measurement()


func get_nominal_triangles() -> int:
    var distribution := manager.get_distribution()
    var total := 0

    for level in range(TRIANGLE_COUNTS.size()):
        total += (
            int(distribution.get(level, 0))
            * TRIANGLE_COUNTS[level]
        )

    return total


func get_mode() -> String:
    if dynamic_lod:
        return "dynamic"

    return "fixed_%d" % fixed_level


func print_distribution() -> void:
    var distribution := manager.get_distribution()

    print(
        "[LOD] mode=%s trees=%d lod0=%d lod1=%d lod2=%d nominal_triangles=%d transitions=%d"
        % [
            get_mode(),
            tree_count,
            distribution.get(0, 0),
            distribution.get(1, 0),
            distribution.get(2, 0),
            get_nominal_triangles(),
            manager.get_transition_count()
        ]
    )


func begin_measurement() -> void:
    if measuring:
        print("[Benchmark] CANCELLED")

    warmup = 2.0
    sample_elapsed = 0.0
    sample_frames = 0
    fps_min = INF
    fps_max = 0.0
    measuring = true

    manager.reset_transition_count()

    print(
        "[Benchmark] START mode=%s trees=%d camera=%s"
        % [get_mode(), tree_count, str(camera.position)]
    )


func update_measurement(delta: float) -> void:
    if not measuring or delta <= 0.0:
        return

    if warmup > 0.0:
        warmup -= delta
        return

    sample_elapsed += delta
    sample_frames += 1

    fps_min = minf(fps_min, 1.0 / delta)
    fps_max = maxf(fps_max, 1.0 / delta)

    if sample_elapsed < 5.0:
        return

    measuring = false

    var draw_calls := RenderingServer.get_rendering_info(
        RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
    )

    var primitives := RenderingServer.get_rendering_info(
        RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
    )

    print(
        "[Benchmark] RESULT mode=%s trees=%d fps_min=%.2f fps_avg=%.2f fps_max=%.2f frame_ms=%.2f draw_calls=%d rendered_primitives=%d samples=%d camera=%s"
        % [
            get_mode(),
            tree_count,
            fps_min,
            sample_frames / sample_elapsed,
            fps_max,
            sample_elapsed * 1000.0 / sample_frames,
            draw_calls,
            primitives,
            sample_frames,
            str(camera.position)
        ]
    )

    print_distribution()


func move_camera(delta: float) -> void:
    var direction := Vector3.ZERO

    if Input.is_physical_key_pressed(KEY_W):
        direction -= camera.global_transform.basis.z

    if Input.is_physical_key_pressed(KEY_S):
        direction += camera.global_transform.basis.z

    if Input.is_physical_key_pressed(KEY_A):
        direction -= camera.global_transform.basis.x

    if Input.is_physical_key_pressed(KEY_D):
        direction += camera.global_transform.basis.x

    if Input.is_physical_key_pressed(KEY_SPACE):
        direction += Vector3.UP

    if Input.is_physical_key_pressed(KEY_CTRL):
        direction += Vector3.DOWN

    var speed := 12.0

    if Input.is_physical_key_pressed(KEY_SHIFT):
        speed = 35.0

    if direction.length_squared() > 0.0:
        camera.position += direction.normalized() * speed * delta

    camera.position.y = maxf(camera.position.y, 1.5)


func _process(delta: float) -> bool:
    if not is_instance_valid(camera):
        return false

    move_camera(delta)

    var now := Time.get_ticks_usec()

    if last_frame_usec > 0:
        update_measurement(
            float(now - last_frame_usec) / 1000000.0
        )

    last_frame_usec = now

    hud_elapsed += delta

    if hud_elapsed < 0.25:
        return false

    hud_elapsed = 0.0

    var distribution := manager.get_distribution()

    var mode := "Dinâmico"

    if not dynamic_lod:
        mode = "Fixo - LOD %d" % fixed_level

    var measurement := "Concluída"

    if measuring:
        measurement = "Estabilizando" if warmup > 0.0 else "Medindo"

    status.text = (
        "Modo: %s\\n"
        + "FPS: %d\\n"
        + "Árvores: %d\\n"
        + "LOD 0: %d | LOD 1: %d | LOD 2: %d\\n"
        + "Triângulos nominais: %d\\n"
        + "Transições: %d\\n"
        + "Medição: %s\\n\\n"
        + "WASD - Movimentar\\n"
        + "Espaço / Ctrl - Subir / Descer\\n"
        + "Shift - Acelerar\\n"
        + "L - Alternar modo\\n"
        + "Q / E / R - LOD fixo\\n"
        + "0-8 - Quantidade de árvores\\n"
        + "F - Medir desempenho\\n"
        + "T - Restaurar câmera\\n"
        + "ESC - Sair"
    ) % [
        mode,
        Engine.get_frames_per_second(),
        tree_count,
        distribution.get(0, 0),
        distribution.get(1, 0),
        distribution.get(2, 0),
        get_nominal_triangles(),
        manager.get_transition_count(),
        measurement
    ]

    return false


func select_fixed_level(level: int) -> void:
    fixed_level = level
    dynamic_lod = false
    apply_lod_mode()


func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        yaw -= event.relative.x * 0.002
        pitch -= event.relative.y * 0.002

        pitch = clampf(pitch, -1.5, 1.5)

        camera.rotation = Vector3(pitch, yaw, 0.0)
        return

    if not event is InputEventKey:
        return

    if not event.pressed or event.echo:
        return

    match event.keycode:
        KEY_L:
            dynamic_lod = not dynamic_lod
            apply_lod_mode()
        KEY_Q:
            select_fixed_level(0)
        KEY_E:
            select_fixed_level(1)
        KEY_R:
            select_fixed_level(2)
        KEY_F:
            begin_measurement()
        KEY_T:
            camera.position = Vector3(0, 24, 65)
            camera.look_at(Vector3(0, 3, 0))
            yaw = camera.rotation.y
            pitch = camera.rotation.x
            apply_lod_mode()
        KEY_0:
            generate_trees(0)
        KEY_1:
            generate_trees(1)
        KEY_2:
            generate_trees(10)
        KEY_3:
            generate_trees(20)
        KEY_4:
            generate_trees(50)
        KEY_5:
            generate_trees(100)
        KEY_6:
            generate_trees(200)
        KEY_7:
            generate_trees(500)
        KEY_8:
            generate_trees(1000)
        KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
            quit()
