extends Resource

@export var cloud_count: int = 12
@export var base_altitude: float = 65.0
@export var top_altitude: float = 85.0

@export var minimum_width: float = 30.0
@export var maximum_width: float = 55.0

@export var distribution_radius: float = 220.0
@export var wind_speed: float = 0.5
@export var wind_direction: Vector3 = Vector3(1.0, 0.0, 0.3)

@export var particles_per_cloud: int = 8
@export var maximum_fog_density: float = 0.12
@export var seed_value: int = 2026
