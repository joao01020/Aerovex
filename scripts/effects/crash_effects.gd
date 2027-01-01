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

const ImpactAudio = preload(
	"res://scripts/aircraft/drone_impact_audio.gd"
)

var aircraft: RigidBody3D
var impact_audio: Node3D
var smoke_emitters: Array[CPUParticles3D] = []
var detached_blades: Dictionary = {}
var debris_objects: Array[Node3D] = []

var trauma: float = 0.0

func _ready() -> void:
	aircraft = get_parent() as RigidBody3D

	impact_audio = ImpactAudio.new()
	impact_audio.name = "DroneImpactAudio"
	var damage_system = aircraft.get_node_or_null("DamageSystem")
	if is_instance_valid(damage_system):
		impact_audio.configure_thresholds(
			damage_system.impact_threshold,
			damage_system.critical_impact
		)
	add_child(impact_audio)

	var positions: Array[Vector3] = [
		Vector3(-0.73, 0.1, -0.67),
		Vector3(0.73, 0.1, -0.67),
		Vector3(-0.73, 0.1, 0.67),
		Vector3(0.73, 0.1, 0.67)
	]

	for pos in positions:
		var smoke := Smoke.new()
		add_child(smoke)
		smoke.position = pos * 0.30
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
	sparks.configure_compact_drone()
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
	if is_instance_valid(impact_audio):
		impact_audio.stop_all()

	trauma = 0.0
	detached_blades.clear()

	for smoke in smoke_emitters:
		smoke.emitting = false

	for fragment in debris_objects:
		if is_instance_valid(fragment):
			fragment.queue_free()

	debris_objects.clear()


func register_contact_audio(
	intensity: float,
	world_position: Vector3,
	ground_or_tumble: bool = false
) -> void:
	if is_instance_valid(impact_audio):
		impact_audio.play_impact(intensity, world_position, ground_or_tumble)




func register_scrape_audio(speed: float, world_position: Vector3) -> void:
	if is_instance_valid(impact_audio):
		impact_audio.play_scrape(speed, world_position)


func stop_scrape_audio() -> void:
	if is_instance_valid(impact_audio):
		impact_audio.stop_scrape()
