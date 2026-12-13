extends RefCounted


static func run(world: Node) -> void:
    var groups: Dictionary = {}
    var city_objects: Dictionary = {}
    var pattern := RegEx.new()
    pattern.compile("[0-9]+$")

    for node in world.find_children(
        "*", "MeshInstance3D", true, false
    ):
        var visual := node as MeshInstance3D

        if visual.mesh == null:
            continue

        if not visual.is_visible_in_tree():
            continue

        var owner_node: Node = visual

        while owner_node != world:
            if owner_node.get_script() != null:
                break

            owner_node = owner_node.get_parent()

        var script := owner_node.get_script() as Script
        var key := "Unclassified"

        if script != null:
            key = script.resource_path

        if key == "res://scripts/environment/city_generator.gd":
            var object_name := pattern.sub(
                String(visual.name), "", true
            )
            if object_name.begins_with("@MeshInstance3D@"):
                var parent_path := String(
                    owner_node.get_path_to(visual.get_parent())
                )
                object_name = pattern.sub(parent_path, "", true)

            city_objects[object_name] = int(
                city_objects.get(object_name, 0)
            ) + 1

        if not groups.has(key):
            groups[key] = {
                "objects": 0,
                "surfaces": 0
            }

        groups[key]["objects"] += 1
        groups[key]["surfaces"] += visual.mesh.get_surface_count()

    var keys := groups.keys()

    keys.sort_custom(
        func(a, b) -> bool:
            return groups[a]["surfaces"] > groups[b]["surfaces"]
    )

    print("")
    print("===== RENDERING AUDIT =====")

    for key in keys:
        print(
            "[RenderAudit] ",
            key,
            " | Objects: ",
            groups[key]["objects"],
            " | Surfaces: ",
            groups[key]["surfaces"]
        )

    print("===== END RENDERING AUDIT =====")


    var city_keys := city_objects.keys()

    city_keys.sort_custom(
        func(a, b) -> bool:
            return city_objects[a] > city_objects[b]
    )

    for key in city_keys:
        print(
            "[CityAudit] ",
            key,
            " | Objects: ",
            city_objects[key]
        )
