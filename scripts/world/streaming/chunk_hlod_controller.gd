extends RefCounted

const Config = preload(
    "res://scripts/world/streaming/chunk_hlod_config.gd"
)

const Builder = preload(
    "res://scripts/world/streaming/chunk_hlod_builder.gd"
)

var config := Config.new()

var _builder := Builder.new()
var _regions: Dictionary = {}
var _hidden: Dictionary = {}
var _container: Node3D


func initialize(city: Node3D) -> bool:
    if not is_instance_valid(city):
        return false

    if is_instance_valid(_container):
        return false

    if not config.is_valid():
        return false

    _container = Node3D.new()
    _container.name = "RegionalHLOD"
    city.add_child(_container)

    for child in city.get_children():
        if not child is MultiMeshInstance3D:
            continue

        if child.get_meta("global_batch", false):
            continue

        if not child.has_meta("chunk_coordinate"):
            continue

        if not child.visible:
            continue

        if child.multimesh == null:
            continue

        var batch_name := String(child.name)

        if not (
            batch_name.begins_with("CityGeometryBatch")
            or batch_name.begins_with("CityWindowsBatch")
            or batch_name.begins_with("ReflectiveGlassBatch")
        ):
            continue

        var coordinate: Vector2i = child.get_meta(
            "chunk_coordinate"
        )

        if not _regions.has(coordinate):
            _regions[coordinate] = {
                "entries": [],
                "level": -1,
                "bounds": AABB(),
                "has_bounds": false
            }

        var region: Dictionary = _regions[coordinate]

        var bounds: AABB = (
            child.transform * child.get_aabb()
        )

        if region["has_bounds"]:
            var previous: AABB = region["bounds"]
            region["bounds"] = previous.merge(bounds)
        else:
            region["bounds"] = bounds
            region["has_bounds"] = true

        var middle := _builder.build_batch(
            child, Config.Level.SIMPLIFIED
        )

        var distant := _builder.build_batch(
            child, Config.Level.DISTANT
        )

        for proxy in [middle, distant]:
            if is_instance_valid(proxy):
                _container.add_child(proxy)

        region["entries"].append({
            "original": child,
            "middle": middle,
            "distant": distant
        })

    print("[HLOD] Registered regions: ", _regions.size())

    return not _regions.is_empty()


func restore_all() -> void:
    for node in _hidden.keys():
        if is_instance_valid(node):
            node.visible = _hidden[node]

    _hidden.clear()

    for region in _regions.values():
        for entry in region["entries"]:
            for key in ["middle", "distant"]:
                var proxy = entry[key]

                if is_instance_valid(proxy):
                    proxy.hide()


func update(
    positions: Array[Vector3],
    active_instances: Dictionary
) -> void:
    restore_all()

    if not config.is_valid():
        return

    for coordinate in _regions:
        var region: Dictionary = _regions[coordinate]
        var bounds: AABB = region["bounds"]

        var distance := config.get_nearest_distance(
            bounds, positions
        )

        var level := config.select_level(
            distance, region["level"]
        )

        region["level"] = level

        if level == Config.Level.FULL:
            continue

        var instance = active_instances.get(coordinate)

        for entry in region["entries"]:
            var original = entry["original"]

            if not is_instance_valid(original):
                continue

            var target: MultiMeshInstance3D = original

            if is_instance_valid(instance):
                target = null

                for child in instance.get_children():
                    if not child is MultiMeshInstance3D:
                        continue

                    if child.multimesh == original.multimesh:
                        target = child
                        break

            if not is_instance_valid(target):
                continue

            if not target.is_visible_in_tree():
                continue

            var proxy = entry[
                "middle" if level == Config.Level.SIMPLIFIED
                else "distant"
            ]

            # Keep structural geometry if no proxy exists.
            if not is_instance_valid(proxy):
                if String(original.name).begins_with(
                    "CityGeometryBatch"
                ):
                    continue

                if level != Config.Level.DISTANT:
                    continue

            _hidden[target] = target.visible
            target.hide()

            if is_instance_valid(proxy):
                proxy.show()


func get_level_distribution() -> Dictionary:
    var result := {
        Config.Level.FULL: 0,
        Config.Level.SIMPLIFIED: 0,
        Config.Level.DISTANT: 0
    }

    for region in _regions.values():
        var level: int = region["level"]

        if result.has(level):
            result[level] += 1

    return result


func shutdown() -> void:
    restore_all()

    if is_instance_valid(_container):
        _container.queue_free()

    _regions.clear()
    _container = null
