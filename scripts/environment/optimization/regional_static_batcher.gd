extends RefCounted


static func merge_regions(
    root: Node3D,
    entries: Array[Dictionary],
    region_size: float,
    prefix: String
) -> void:
    var groups: Dictionary = {}

    for entry in entries:
        var visual := entry["visual"] as MeshInstance3D

        if not is_instance_valid(visual):
            continue

        if visual.mesh == null or not visual.visible:
            continue

        if visual.get_script() != null:
            continue

        if visual.mesh.get_surface_count() != 1:
            continue

        if visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
            continue

        var material := (
            visual.get_active_material(0)
            as StandardMaterial3D
        )

        if material == null:
            continue

        if material.emission_enabled:
            continue

        if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
            continue

        var pose := (
            root.global_transform.affine_inverse()
            * visual.global_transform
        )

        if not pose.basis.is_equal_approx(
            pose.basis.orthonormalized()
        ):
            continue

        if material.uv1_triplanar:
            if not material.uv1_world_triplanar:
                continue

            if not pose.basis.is_equal_approx(Basis.IDENTITY):
                continue

        if material.uv2_triplanar:
            continue

        var region := Vector2i(
            floori(pose.origin.x / region_size),
            floori(pose.origin.z / region_size)
        )

        var material_key: String = str(
            entry.get(
                "material_key",
                material.get_instance_id()
            )
        )

        # Keep compatible vertex formats together.
        var arrays := visual.mesh.surface_get_arrays(0)
        var layout := ""

        for slot in arrays:
            layout += (
                "1"
                if slot != null and not slot.is_empty()
                else "0"
            )

        var key: String = "%d_%d_%s_%d_%s" % [
            region.x,
            region.y,
            material_key,
            visual.layers,
            layout
        ]

        if not groups.has(key):
            groups[key] = []

        groups[key].append({
            "visual": visual,
            "pose": pose
        })

    var originals := 0
    var batches := 0

    for key in groups:
        var parts: Array = groups[key]

        if parts.size() < 2:
            continue

        var first := parts[0]["visual"] as MeshInstance3D

        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)

        for part in parts:
            var visual := part["visual"] as MeshInstance3D

            surface.append_from(
                visual.mesh,
                0,
                part["pose"]
            )

        surface.set_material(
            first.get_active_material(0)
        )

        var mesh := surface.commit()

        if mesh == null:
            continue

        var batch := MeshInstance3D.new()

        batch.name = prefix + "_" + str(batches)
        batch.mesh = mesh
        batch.layers = first.layers

        batch.cast_shadow = (
            GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        )

        root.add_child(batch)

        for part in parts:
            var visual := part["visual"] as MeshInstance3D
            visual.hide()

        originals += parts.size()
        batches += 1

    print(
        "[", prefix, "] Original: ", originals,
        " | Batches: ", batches,
        " | Saved: ", originals - batches
    )
