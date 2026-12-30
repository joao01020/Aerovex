extends RefCounted


static func merge_children(
    parent: Node3D,
    only_entrance_metal: bool = false
) -> int:
    var groups: Dictionary = {}
    var removed := 0

    for child in parent.get_children():
        if not child is MeshInstance3D:
            continue

        var visual := child as MeshInstance3D

        if visual.mesh == null:
            continue

        if visual.get_child_count() > 0:
            continue

        if visual.get_script() != null:
            continue

        if not visual.visible:
            continue

        if visual.mesh.get_surface_count() != 1:
            continue

        var material := visual.get_active_material(0)

        if not material is StandardMaterial3D:
            continue

        if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
            continue

        if material.emission_enabled:
            continue

        if only_entrance_metal:
            if material.resource_path != "res://assets/materials/environment/subway_metal.tres":
                continue

            if not material.uv1_triplanar:
                continue

            if not material.uv1_world_triplanar:
                continue

            if material.uv2_triplanar:
                continue

            if visual.transform.basis != Basis.IDENTITY:
                continue

        elif material.uv1_triplanar or material.uv2_triplanar:
            continue

        if visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
            continue

        if not groups.has(material):
            groups[material] = []

        groups[material].append(visual)

    for material in groups:
        var parts: Array = groups[material]

        if parts.size() <= 1:
            continue

        var tool := SurfaceTool.new()
        tool.begin(Mesh.PRIMITIVE_TRIANGLES)

        for visual in parts:
            tool.append_from(
                visual.mesh,
                0,
                visual.transform
            )

        var mesh := tool.commit()

        if mesh == null:
            continue

        var merged := MeshInstance3D.new()
        merged.name = (
            "EntranceMetalBatch"
            if only_entrance_metal
            else "StaticMaterialBatch"
        )
        merged.mesh = mesh
        merged.material_override = material
        merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

        parent.add_child(merged, true)

        for visual in parts:
            parent.remove_child(visual)
            visual.queue_free()

        removed += parts.size() - 1

    return removed
