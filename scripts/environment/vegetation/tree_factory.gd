extends RefCounted

const LodConfig = preload(
    "res://scripts/environment/lod/lod_config.gd"
)

const LodInstance = preload(
    "res://scripts/environment/lod/lod_instance.gd"
)

const VegetationConfig = preload(
    "res://scripts/environment/vegetation/vegetation_config.gd"
)

const TREE_LOD_0 = preload(
    "res://assets/models/environment/trees/jacaranda/lod0.glb"
)

const TREE_LOD_1 = preload(
    "res://assets/models/environment/trees/jacaranda/lod1.glb"
)

const TREE_LOD_2 = preload(
    "res://assets/models/environment/trees/jacaranda/lod2.glb"
)


func create_tree(
    origin: Vector3,
    trunk_height: float,
    angle: float,
    config: VegetationConfig
) -> Node3D:
    if config == null or config.tree_scale <= 0.0:
        return null

    var lod_config := LodConfig.new()
    lod_config.distances = config.lod_distances
    lod_config.hysteresis = config.lod_hysteresis

    if not lod_config.is_valid():
        return null

    var tree := Node3D.new()
    tree.position = origin

    var visual := LodInstance.new()
    visual.name = "Visual"
    visual.position.y = 0.26
    visual.scale = Vector3.ONE * config.tree_scale
    visual.rotation.y = angle

    var models: Array[PackedScene] = [
        TREE_LOD_0,
        TREE_LOD_1,
        TREE_LOD_2
    ]

    if not visual.configure(models, lod_config):
        visual.free()
        tree.free()
        return null

    visual.level_changed.connect(
        func(_previous: int, _current: int) -> void:
            configure_shadows(visual, config.cast_shadows)
    )

    tree.add_child(visual)

    if not visual.set_level(models.size() - 1):
        tree.free()
        return null

    add_collision(
        tree,
        "TrunkCollision",
        Vector3(0, trunk_height / 2.0 + 0.2, 0),
        Vector3(0.45, trunk_height, 0.45)
    )

    add_collision(
        tree,
        "LowerCanopyCollision",
        Vector3(0, trunk_height + 0.5, 0),
        Vector3(3.0, 2.5, 3.0)
    )

    add_collision(
        tree,
        "UpperCanopyCollision",
        Vector3(0, trunk_height + 2.0, 0),
        Vector3(2.0, 1.5, 2.0)
    )

    return tree


func add_collision(
    parent: Node3D,
    body_name: String,
    center: Vector3,
    size: Vector3
) -> void:
    var body := StaticBody3D.new()
    body.name = body_name
    body.position = center

    var shape := BoxShape3D.new()
    shape.size = size

    var collider := CollisionShape3D.new()
    collider.shape = shape

    body.add_child(collider)
    parent.add_child(body)


func configure_shadows(
    node: Node,
    enabled: bool
) -> void:
    if node is GeometryInstance3D:
        node.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_ON
            if enabled
            else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

    for child in node.get_children():
        configure_shadows(child, enabled)
