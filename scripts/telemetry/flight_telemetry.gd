extends Node

@export var drone: RigidBody3D

var speed_kmh: float = 0.0
var altitude: float = 0.0
var vertical_speed: float = 0.0
var heading: float = 0.0
var pitch: float = 0.0
var roll: float = 0.0
var flight_time: float = 0.0

func _physics_process(delta: float) -> void:
	if not is_instance_valid(drone):
		return

	var velocity := drone.linear_velocity

	speed_kmh = Vector2(
		velocity.x,
		velocity.z
	).length() * 3.6

	altitude = maxf(0.0, drone.global_position.y)
	vertical_speed = velocity.y

	heading = fposmod(
		-rad_to_deg(drone.global_rotation.y),
		360.0
	)

	pitch = rad_to_deg(drone.global_rotation.x)
	roll = rad_to_deg(drone.global_rotation.z)

	if drone.call("is_flying"):
		flight_time += delta

func get_cardinal_direction() -> String:
	var directions := [
		"N", "NE", "E", "SE",
		"S", "SW", "W", "NW"
	]

	var index := int(round(heading / 45.0)) % 8

	return directions[index]

func get_flight_mode() -> String:
	if not is_instance_valid(drone):
		return "OFFLINE"

	if drone.has_method("get_flight_mode"):
		return str(drone.call("get_flight_mode"))

	return "UNKNOWN"
