extends Node

@export var interaction_distance: float = 2.5
@export var deployment_distance: float = 4.0

var interaction_requested: bool = false
var interaction_message: String = ""

const PICKUP_AUDIO_PATH := "res://assets/audio/interactions/item_pickup.wav"

var pickup_audio: AudioStreamPlayer


@onready var player = $"../Player"
@onready var drone = $"../Drone"
@onready var inventory = $"../PlayerInventory"
@onready var camera: Camera3D = $"../Player/Head/PlayerCamera"


func _unhandled_key_input(event: InputEvent) -> void:
    if not player.controls_enabled:
        return

    if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
        return

    if event is InputEventKey:
        if event.pressed and not event.echo:
            if event.physical_keycode == KEY_E:
                interaction_requested = true
                get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
    interaction_message = ""

    var requested := interaction_requested
    interaction_requested = false

    if not player.controls_enabled:
        return

    if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
        return

    if inventory.inventory_open:
        return

    if process_interactable(requested):
        return

    if inventory.has_drone():
        if inventory.is_drone_selected():
            process_deployment(requested)
    else:
        process_collection(requested)


func cast_interaction_ray(distance: float) -> Dictionary:
    var origin := camera.global_position

    var destination := (
        origin - camera.global_transform.basis.z * distance
    )

    var query := PhysicsRayQueryParameters3D.create(
        origin,
        destination
    )

    query.exclude = [player.get_rid()]
    query.collide_with_areas = false

    return camera.get_world_3d().direct_space_state.intersect_ray(
        query
    )


func process_collection(requested: bool) -> void:
    var hit := cast_interaction_ray(interaction_distance)

    if hit.is_empty():
        return

    if hit["collider"] != drone:
        return

    if not drone.can_be_collected():
        interaction_message = "Drone indisponivel para coleta"
        return

    interaction_message = "[E] Recolher drone"

    if not requested:
        return

    if drone.store_equipment():
        if inventory.store_drone(drone):
            interaction_message = "Drone guardado"

            _play_pickup_audio()

            print("[Inventory] Drone collected")
        else:
            push_warning("[Inventory] Drone storage failed")


func process_deployment(requested: bool) -> void:
    var hit := cast_interaction_ray(deployment_distance)

    if hit.is_empty():
        interaction_message = "Olhe para uma superficie"
        return

    var normal: Vector3 = hit["normal"]

    if normal.dot(Vector3.UP) < 0.98:
        interaction_message = "Superficie invalida"
        return

    if not hit["collider"] is StaticBody3D:
        interaction_message = "Superficie invalida"
        return

    var point: Vector3 = hit["position"]

    var collision: CollisionShape3D = drone.get_node("Collision")
    var shape := collision.shape as BoxShape3D

    if shape == null:
        return

    var pose := Transform3D(
        Basis(Vector3.UP, player.global_rotation.y),
        point + Vector3.UP * (shape.size.y * 0.5 + 0.04)
    )

    if not placement_is_clear(pose, shape):
        interaction_message = "Espaco insuficiente"
        return

    interaction_message = "[E] Posicionar drone"

    if not requested:
        return

    if drone.deploy_equipment(pose):
        inventory.release_drone()
        interaction_message = "Drone posicionado"

        print("[Inventory] Drone deployed")


func placement_is_clear(
    pose: Transform3D,
    shape: BoxShape3D
) -> bool:
    var query := PhysicsShapeQueryParameters3D.new()

    query.shape = shape
    query.transform = pose
    query.exclude = [drone.get_rid()]
    query.collide_with_bodies = true
    query.collide_with_areas = false

    var hits := camera.get_world_3d().direct_space_state.intersect_shape(
        query,
        1
    )

    return hits.is_empty()


func process_interactable(requested: bool) -> bool:
    var hit := cast_interaction_ray(interaction_distance)

    if hit.is_empty():
        return false

    var target = hit["collider"]

    if not is_instance_valid(target):
        return false

    if not target.has_method("get_interaction_prompt"):
        return false

    if not target.has_method("can_interact"):
        return false

    if not target.has_method("interact"):
        return false

    if not target.can_interact():
        return true

    interaction_message = target.get_interaction_prompt()

    if requested:
        var pickup_callback := Callable(
            self,
            "_on_pickup_confirmed"
        )

        var connected_for_pickup := false

        if target.has_signal("collected"):
            if not target.is_connected(
                "collected",
                pickup_callback
            ):
                connected_for_pickup = (
                    target.connect(
                        "collected",
                        pickup_callback,
                        CONNECT_ONE_SHOT
                    ) == OK
                )

        target.interact()

        if connected_for_pickup:
            if is_instance_valid(target):
                if target.is_connected(
                    "collected",
                    pickup_callback
                ):
                    target.disconnect(
                        "collected",
                        pickup_callback
                    )

    return true


func _ready() -> void:
    if not ResourceLoader.exists(PICKUP_AUDIO_PATH):
        push_warning("[PickupAudio] Audio file unavailable")
        return

    var sound := load(PICKUP_AUDIO_PATH) as AudioStream

    if sound == null:
        push_warning("[PickupAudio] Invalid audio")
        return

    pickup_audio = AudioStreamPlayer.new()
    pickup_audio.name = "ItemPickupAudio"
    pickup_audio.stream = sound
    pickup_audio.volume_db = -6.0
    pickup_audio.max_polyphony = 1

    add_child(pickup_audio)

    print("[PickupAudio] Shared player initialized")


func _on_pickup_confirmed(item_id: String) -> void:
    _play_pickup_audio()

    print("[PickupAudio] Item collected: ", item_id)


func _play_pickup_audio() -> void:
    if not is_instance_valid(pickup_audio):
        return

    pickup_audio.stop()
    pickup_audio.play()
