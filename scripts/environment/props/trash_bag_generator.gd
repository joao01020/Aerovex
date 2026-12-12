extends RefCounted

const BAG_MODEL = preload(
    "res://assets/models/props/trash_bag/trash-bag.glb"
)

const ResidentialLayout = preload(
    "res://scripts/environment/layout/organic_residential_layout.gd"
)

const MAX_BAGS := 15
const MAX_CLUSTERS := 6

var rng := RandomNumberGenerator.new()


func generate(parent: Node3D) -> void:
    rng.seed = 83921

    var model := BAG_MODEL.instantiate()
    var mesh_instance := model.get_node_or_null("trashbag") as MeshInstance3D

    if mesh_instance == null or mesh_instance.mesh == null:
        model.free()
        push_error("[TrashBags] Mesh not found.")
        return

    var mesh := mesh_instance.mesh
    var bounds := mesh.get_aabb()
    model.free()

    var transforms: Array[Transform3D] = []
    var cluster_count := 0

    var candidates: Array[Vector3] = []

    for x in [36.0, 72.0]:
        for z in [-36.0, 0.0, 36.0]:
            for dx in [-6.5, 6.5]:
                for dz in [-6.5, 6.5]:
                    var house := Vector3(x + dx, 0.0, z + dz)

                    if ResidentialLayout.can_place_house(house):
                        candidates.append(house)

    while not candidates.is_empty():
        if cluster_count >= MAX_CLUSTERS:
            break

        if transforms.size() >= MAX_BAGS:
            break

        var index := rng.randi_range(0, candidates.size() - 1)
        var house: Vector3 = candidates.pop_at(index)

        var side := -1.0 if rng.randf() < 0.5 else 1.0

        var center := house + Vector3(
            side * 5.7,
            0.0,
            rng.randf_range(-2.0, 2.0)
        )

        if ResidentialLayout.distance_to_road(center) < 4.5:
            continue

        var count := mini(
            rng.randi_range(2, 4),
            MAX_BAGS - transforms.size()
        )

        for i in range(count):
            var size := rng.randf_range(0.65, 1.15)
            var angle := rng.randf_range(0.0, TAU)

            var position := center + Vector3(
                rng.randf_range(-0.12, 0.12),
                0.0,
                float(i) * 0.48 + rng.randf_range(-0.08, 0.08)
            )

            position.y = -bounds.position.y * size + 0.005

            var basis := Basis(Vector3.UP, angle).scaled(
                Vector3(
                    size,
                    size * rng.randf_range(0.85, 1.0),
                    size
                )
            )

            transforms.append(
                Transform3D(basis, position)
            )

        cluster_count += 1

    if transforms.is_empty():
        print("[TrashBags] No valid placement found.")
        return

    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = transforms.size()

    for i in range(transforms.size()):
        batch.set_instance_transform(i, transforms[i])

    var visual := MultiMeshInstance3D.new()
    visual.name = "TrashBags"
    visual.multimesh = batch
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    parent.add_child(visual)

    print(
        "[TrashBags] Generated: ", transforms.size(),
        " | Clusters: ", cluster_count
    )
