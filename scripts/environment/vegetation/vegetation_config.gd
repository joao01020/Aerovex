extends Resource

@export var tree_scale: float = 0.3
@export var lod_distances: PackedFloat32Array = PackedFloat32Array([
    20.0,
    50.0
])

@export var lod_hysteresis: float = 5.0
@export var lod_update_interval: float = 0.2
@export var cast_shadows: bool = false
