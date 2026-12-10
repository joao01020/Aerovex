extends Node3D

const Sparks = preload(
	"res://scripts/effects/impact_sparks.gd"
)

const Smoke = preload(
	"res://scripts/effects/motor_smoke.gd"
)

const Debris = preload(
	"res://scripts/effects/debris.gd"
)

var aircraft: RigidBody3D
var smoke_emitters: Array[CPUParticles3D] = []
var detached_blades: Dictionary = {}
var debris_objects: Array[Node3D] = []

var trauma: float = 0.0

func _ready() -> void:
	aircraft = get_parent() as RigidBody3D

	var positions: Array[Vector3] = [
		Vector3(-0.73, 0.1, -0.67),
		Vector3(0.73, 0.1, -0.67),
		Vector3(-0.73, 0.1, 0.67),
		Vector3(0.73, 0.1, 0.67)
	]

	for pos in positions:
		var smoke := Smoke.new()
		add_child(smoke)
		smoke.position = pos
		smoke_emitters.append(smoke)

func _process(delta: float) -> void:
	trauma = move_toward(
		trauma, 0.0, delta * 1.8
	)

func register_crash(
	intensity: float,
	world_position: Vector3
) -> void:
	var sparks := Sparks.new()

	get_tree().current_scene.add_child(sparks)
	sparks.global_position = world_position
	sparks.burst(intensity)

	trauma = clampf(
		trauma + intensity / 15.0,
		0.0,
		1.0
	)

func update_motors(motors: Array) -> void:
	for i in range(smoke_emitters.size()):
		smoke_emitters[i].update_health(motors[i])

func detach_blade(source: MeshInstance3D) -> void:
	var id := source.get_instance_id()

	if detached_blades.has(id):
		return

	detached_blades[id] = true

	var fragment := Debris.new()

	get_tree().current_scene.add_child(fragment)
	fragment.add_collision_exception_with(aircraft)

	debris_objects.append(fragment)

	fragment.initialize(
		source,
		aircraft.linear_velocity
	)

func get_shake_strength() -> float:
	return trauma * trauma

func repair() -> void:
	trauma = 0.0
	detached_blades.clear()

	for smoke in smoke_emitters:
		smoke.emitting = false

	for fragment in debris_objects:
		if is_instance_valid(fragment):
			fragment.queue_free()

	debris_objects.clear()
