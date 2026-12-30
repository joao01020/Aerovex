extends RefCounted

const TEXTURE_PATH := "res://assets/textures/environment/graffiti/"

const PLACEMENTS := {
    Vector3(29.5, 0.0, 6.5): [
        {
            "texture": "hurtip",
            "width": 2.5,
            "height": 1.05,
            "offset": -2.0
        },
        {
            "texture": "salve011",
            "width": 3.5,
            "height": 2.25,
            "offset": -1.0
        }
    ],
    Vector3(29.5, 0.0, 29.5): [
        {
            "texture": "moska",
            "width": 2.2,
            "height": 1.65,
            "offset": 0.0
        }
    ],
    Vector3(65.5, 0.0, 42.5): [
        {
            "texture": "graffiti",
            "width": 1.35,
            "height": 1.65,
            "offset": -2.0,
            "side": 1.0
        }
    ]
}


static func generate(
    city: Node3D,
    house_origin: Vector3,
    base: Vector3,
    size_value: Vector3
) -> void:
    if not PLACEMENTS.has(house_origin):
        return

    for placement in PLACEMENTS[house_origin]:
        var graffiti := create_graffiti(
            city, base, size_value, placement
        )

        if placement["texture"] == "hurtip" and graffiti != null:
            register_augusto_spawn(city, graffiti, house_origin.y)


static func create_graffiti(
    city: Node3D,
    base: Vector3,
    size_value: Vector3,
    placement: Dictionary
) -> MeshInstance3D:
    var texture_name: String = placement["texture"]

    var texture := load(
        TEXTURE_PATH + texture_name + ".png"
    ) as Texture2D

    if texture == null:
        push_error("[ResidentialGraffiti] Missing texture: " + texture_name)
        return null

    var width: float = minf(
        float(placement["width"]),
        size_value.z - 0.5
    )

    var height := width * (
        float(texture.get_height()) /
        float(texture.get_width())
    )

    var material := StandardMaterial3D.new()
    material.albedo_texture = texture
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    material.alpha_scissor_threshold = 0.3
    material.roughness = 1.0
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

    var mesh := QuadMesh.new()
    mesh.size = Vector2(width, height)

    var instance := MeshInstance3D.new()
    instance.name = "Graffiti_" + texture_name
    instance.mesh = mesh
    instance.material_override = material
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    city.add_child(instance)

    var max_offset := maxf(
        0.0, (size_value.z - width) * 0.5 - 0.15
    )

    var side := float(placement.get("side", -1.0))

    instance.position = base + Vector3(
        side * (size_value.x * 0.5 + 0.025),
        float(placement["height"]),
        clampf(
            float(placement["offset"]),
            -max_offset,
            max_offset
        )
    )

    instance.rotation.y = side * PI * 0.5

    print(
        "[ResidentialGraffiti] Placed: ",
        texture_name,
        " | Position: ",
        instance.position
    )

    return instance


static func register_augusto_spawn(
    city: Node3D,
    graffiti: MeshInstance3D,
    ground_y: float
) -> void:
    if city.has_node("AugustoSpawn"):
        return

    var marker := Marker3D.new()
    marker.name = "AugustoSpawn"

    var wall_normal := graffiti.basis.z.normalized()
    var graffiti_mesh := graffiti.mesh as QuadMesh

    marker.position = (
        graffiti.position
        + wall_normal * 0.90
        + Vector3(
            0.0,
            0.0,
            -(graffiti_mesh.size.x * 0.5 + 0.75)
        )
    )

    marker.position.y = ground_y + 0.20
    marker.rotation.y = graffiti.rotation.y

    city.add_child(marker)

    var manager = preload(
        "res://scripts/npcs/npc_manager.gd"
    ).new()

    manager.name = "NPCManager"
    manager.spawn_point = marker

    city.add_child(manager)

    print("[NPCManager] Augusto spawn point registered.")
