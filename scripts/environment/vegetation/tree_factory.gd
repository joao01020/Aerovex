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


const OITI_LOD_0 = preload(
    "res://assets/models/environment/trees/oiti/lod0.glb"
)

const OITI_LOD_1 = preload(
    "res://assets/models/environment/trees/oiti/lod1.glb"
)

const OITI_LOD_2 = preload(
    "res://assets/models/environment/trees/oiti/lod2.glb"
)


const IPE_LOD_0 = preload(
    "res://assets/models/environment/trees/ipe_amarelo/lod0.glb"
)

const IPE_LOD_1 = preload(
    "res://assets/models/environment/trees/ipe_amarelo/lod1.glb"
)

const IPE_LOD_2 = preload(
    "res://assets/models/environment/trees/ipe_amarelo/lod2.glb"
)


const PITANGUEIRA_LOD_0 = preload(
    "res://assets/models/environment/trees/pitangueira/lod0.glb"
)

const PITANGUEIRA_LOD_1 = preload(
    "res://assets/models/environment/trees/pitangueira/lod1.glb"
)

const PITANGUEIRA_LOD_2 = preload(
    "res://assets/models/environment/trees/pitangueira/lod2.glb"
)


func create_tree(
    origin: Vector3,
    trunk_height: float,
    angle: float,
    config: VegetationConfig,
    species: String = "jacaranda"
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

    if species == "oiti":
        models = [
            OITI_LOD_0,
            OITI_LOD_1,
            OITI_LOD_2
        ]

        visual.position.y = 0.206
        visual.scale = Vector3.ONE

    if species == "ipe_amarelo":
        models = [
            IPE_LOD_0,
            IPE_LOD_1,
            IPE_LOD_2
        ]

        visual.position.y = -0.02
        visual.scale = Vector3.ONE

    if species == "pitangueira":
        models = [
            PITANGUEIRA_LOD_0,
            PITANGUEIRA_LOD_1,
            PITANGUEIRA_LOD_2
        ]

        visual.position.y = 0.0
        visual.scale = Vector3.ONE

    if not visual.configure(models, lod_config):
        visual.free()
        tree.free()
        return null

    configure_shadows(visual, config.cast_shadows)

    tree.add_child(visual)

    if not visual.set_level(models.size() - 1):
        tree.free()
        return null

    if species == "pitangueira":
        add_pitangueira_collision(tree, angle)
        print("[TreeFactory] Pitangueira created at ", origin)
        return tree

    if species == "oiti":
        add_oiti_collision(tree, angle)
        return tree

    if species == "ipe_amarelo":
        add_ipe_collision(tree, angle)
        print("[TreeFactory] Ipe created at ", origin)
        return tree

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


func add_oiti_collision(
    tree: Node3D,
    angle: float
) -> void:
    var body := StaticBody3D.new()
    body.name = "OitiCollision"
    body.position.y = 0.206
    body.rotation.y = angle

    tree.add_child(body)

    # Main trunk.
    var trunk := CylinderShape3D.new()
    trunk.radius = 0.15
    trunk.height = 2.30

    var trunk_collider := CollisionShape3D.new()
    trunk_collider.name = "Trunk"
    trunk_collider.shape = trunk
    trunk_collider.position = Vector3(0.04, 1.15, -0.03)

    body.add_child(trunk_collider)

    # Six main branches.
    for i in range(6):
        var branch_angle := float(i) * TAU / 6.0 + 0.25

        var start := Vector3(
            0.06,
            1.65 + float(i) * 0.09,
            -0.03
        )

        var end := Vector3(
            cos(branch_angle) * 1.15,
            3.15,
            -sin(branch_angle) * 1.15
        )

        add_branch_capsule(
            body,
            "Branch_%02d" % i,
            start,
            end,
            0.055
        )


func add_branch_capsule(
    parent: StaticBody3D,
    collider_name: String,
    start: Vector3,
    end: Vector3,
    radius: float
) -> void:
    var direction := end - start

    if direction.length_squared() < 0.0001:
        return

    var shape := CapsuleShape3D.new()
    shape.radius = radius
    shape.height = direction.length() + radius * 2.0

    var collider := CollisionShape3D.new()
    collider.name = collider_name
    collider.shape = shape

    collider.position = (start + end) * 0.5

    collider.quaternion = Quaternion(
        Vector3.UP,
        direction.normalized()
    )

    parent.add_child(collider)


func add_ipe_collision(
    tree: Node3D,
    angle: float
) -> void:
    var body := StaticBody3D.new()
    body.name = "IpeCollision"
    body.position.y = -0.02
    body.rotation.y = angle

    tree.add_child(body)

    var trunk := CylinderShape3D.new()
    trunk.radius = 0.13
    trunk.height = 2.60

    var collider := CollisionShape3D.new()
    collider.name = "Trunk"
    collider.shape = trunk
    collider.position.y = 1.30

    body.add_child(collider)

    for i in range(5):
        var a := float(i) * TAU / 5.0 + 0.4

        var start := Vector3(
            0.05,
            2.0 + float(i) * 0.12,
            -0.03
        )

        var middle := Vector3(
            cos(a) * 0.65,
            3.1,
            -sin(a) * 0.65
        )

        var end := Vector3(
            cos(a) * 1.4,
            4.0 + sin(float(i) * 1.7) * 0.35,
            -sin(a) * 1.4
        )

        add_branch_capsule(
            body,
            "BranchBase_%02d" % i,
            start,
            middle,
            0.055
        )

        add_branch_capsule(
            body,
            "BranchTip_%02d" % i,
            middle,
            end,
            0.028
        )


func add_pitangueira_collision(
    tree: Node3D,
    angle: float
) -> void:
    var body := StaticBody3D.new()
    body.name = "PitangueiraCollision"
    body.rotation.y = angle
    tree.add_child(body)

    var trunk := CylinderShape3D.new()
    trunk.radius = 0.12
    trunk.height = 1.84

    var collider := CollisionShape3D.new()
    collider.name = "Trunk"
    collider.shape = trunk
    collider.position.y = 0.92
    body.add_child(collider)

    for i in range(6):
        var a := float(i) * TAU / 6.0 + 0.25

        var start := Vector3(
            0.049,
            (1.65 + float(i) * 0.09) * 0.80,
            -0.025
        )

        var end := Vector3(
            cos(a) * 0.943,
            2.52,
            -sin(a) * 0.943
        )

        add_branch_capsule(
            body,
            "Branch_%02d" % i,
            start,
            end,
            0.045
        )
