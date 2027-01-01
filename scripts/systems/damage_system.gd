extends Node

signal impact_detected(intensity: float, damage: float)
signal component_damaged(index: int)
signal drone_destroyed

@export var impact_threshold: float = 1.5
@export var critical_impact: float = 15.0
@export var damage_exponent: float = 2.0

var integrity: float = 100.0

var motor_health: Array[float] = [
	100.0, 100.0, 100.0, 100.0
]

var destroyed: bool = false
var last_impact: float = 0.0
var impact_count: int = 0

var impact_cooldown: float = 0.0

func _physics_process(delta: float) -> void:
	impact_cooldown = maxf(
		0.0,
		impact_cooldown - delta
	)

func register_impact(
	intensity: float,
	local_position: Vector3
) -> void:
	if destroyed or impact_cooldown > 0.0:
		return

	if intensity <= impact_threshold:
		return

	impact_cooldown = 0.35
	last_impact = intensity
	impact_count += 1

	var damage := calculate_damage(intensity)

	integrity = maxf(
		0.0,
		integrity - damage
	)

	var motor_index := get_nearest_motor(
		local_position
	)

	if integrity <= 0.0:
		for i in range(motor_health.size()):
			motor_health[i] = 0.0
	else:
		motor_health[motor_index] = maxf(
			0.0,
			motor_health[motor_index] - damage * 1.5
		)

	impact_detected.emit(intensity, damage)
	component_damaged.emit(motor_index)

	print(
		"Impact: %.1f | Damage: %.1f | Integrity: %.1f"
		% [intensity, damage, integrity]
	)

	if integrity <= 0.0:
		destroyed = true
		drone_destroyed.emit()

func get_nearest_motor(pos: Vector3) -> int:
	var positions: Array[Vector3] = [
		Vector3(-0.73, 0, -0.67),
		Vector3(0.73, 0, -0.67),
		Vector3(-0.73, 0, 0.67),
		Vector3(0.73, 0, 0.67)
	]

	var nearest := 0
	var distance := INF

	for i in range(positions.size()):
		var current := pos.distance_squared_to(
			positions[i]
		)

		if current < distance:
			distance = current
			nearest = i

	return nearest

func get_power_factor() -> float:
	if destroyed:
		return 0.0

	var total := 0.0

	for health in motor_health:
		total += health

	return total / 400.0


func get_weakest_motor_factor() -> float:
	if destroyed:
		return 0.0

	var weakest := 1.0

	for health in motor_health:
		weakest = minf(weakest, health / 100.0)

	return clampf(weakest, 0.0, 1.0)


func get_lift_factor() -> float:
	if destroyed:
		return 0.0

	return lerpf(
		1.0, 0.75,
		get_critical_flight_factor()
	)


func get_climb_factor() -> float:
	if destroyed:
		return 0.0

	return lerpf(
		1.0, 0.25,
		get_critical_flight_factor()
	)


func get_stability_factor() -> float:
	if destroyed:
		return 0.0

	return lerpf(
		1.0, 0.55,
		get_critical_flight_factor()
	)


func get_status() -> String:
	if destroyed:
		return "DESTROYED"

	if integrity <= 25.0:
		return "CRITICAL"

	if integrity <= 70.0:
		return "DAMAGED"

	if integrity < 100.0:
		return "MINOR DAMAGE"

	return "OPERATIONAL"

func repair() -> void:
	integrity = 100.0
	destroyed = false
	last_impact = 0.0
	impact_count = 0
	impact_cooldown = 0.0

	for i in range(motor_health.size()):
		motor_health[i] = 100.0


func calculate_damage(intensity: float) -> float:
	if intensity <= impact_threshold:
		return 0.0

	if intensity >= critical_impact:
		return 100.0

	var impact_range := maxf(
		critical_impact - impact_threshold,
		0.001
	)

	var normalized := clampf(
		(intensity - impact_threshold) / impact_range,
		0.0,
		1.0
	)

	return clampf(
		pow(normalized, damage_exponent) * 100.0,
		0.0,
		100.0
	)


func get_critical_flight_factor() -> float:
	if destroyed:
		return 1.0

	var damage_ratio := clampf(
		(100.0 - integrity) / 100.0,
		0.0, 1.0
	)

	return pow(
		clampf((damage_ratio - 0.5) / 0.5, 0.0, 1.0),
		1.5
	)
