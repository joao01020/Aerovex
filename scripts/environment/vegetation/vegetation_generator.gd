extends Node3D

const VegetationConfig = preload(
    "res://scripts/environment/vegetation/vegetation_config.gd"
)

const TreeFactory = preload(
    "res://scripts/environment/vegetation/tree_factory.gd"
)

const LodManager = preload(
    "res://scripts/environment/lod/lod_manager.gd"
)

const LodInstance = preload(
    "res://scripts/environment/lod/lod_instance.gd"
)

@export var config: VegetationConfig = VegetationConfig.new()

var _factory := TreeFactory.new()
var _manager: LodManager
const DryLeavesGenerator = preload(
    "res://scripts/environment/vegetation/dry_leaves_generator.gd"
)

var _dry_leaves: DryLeavesGenerator

var _tree_count: int = 0


func _ready() -> void:
    if "--enable-vegetation-optimization" in OS.get_cmdline_user_args():
        config = config.duplicate() as VegetationConfig
        config.lod_distances = PackedFloat32Array([10.0, 30.0])
        config.lod_hysteresis = 2.0

        print("[Vegetation] Optimized LOD distances enabled")

    _manager = LodManager.new()
    _manager.name = "LodManager"
    _manager.update_interval = config.lod_update_interval

    add_child(_manager)

    if "--disable-dry-leaves" not in OS.get_cmdline_user_args():

        _dry_leaves = DryLeavesGenerator.new()

        _dry_leaves.name = "DryLeavesGenerator"

        add_child(_dry_leaves)


func create_tree(
    origin: Vector3,
    trunk_height: float,
    species: String = "jacaranda"
) -> bool:
    if _manager == null:
        return false

    var angle := fmod(
        float(_tree_count) * 1.61803398875,
        TAU
    )

    var tree := _factory.create_tree(
        origin,
        trunk_height,
        angle,
        config,
        species
    )

    if tree == null:
        return false

    tree.name = "Tree_%03d" % _tree_count

    add_child(tree)

    tree.add_to_group("street_litter_tree")

    if is_instance_valid(_dry_leaves):

        _dry_leaves.register_tree(
            tree.global_position
        )

    var visual := tree.get_node("Visual") as LodInstance

    _manager.register_instance(visual)

    _tree_count += 1

    return true


func get_tree_count() -> int:
    return _tree_count


func get_lod_distribution() -> Dictionary:
    if _manager == null:
        return {}

    return _manager.get_distribution()


func print_summary() -> void:
    print("[Vegetation] Trees: ", _tree_count)
    print("[Vegetation] Dynamic LOD system initialized")
