extends Node

@export var interaction_distance: float = 2.5
@export var deployment_distance: float = 4.0

var interaction_requested: bool = false
var interaction_message: String = ""

const InvestigationMarkerState = preload("res://scripts/investigations/investigation_marker_state.gd")

signal investigation_started(location_id: String)
var active_investigation_id := ""
var _nearby_investigation_id := ""
var _investigation_scan_remaining := 0.0
var _investigation_notice_remaining := 0.0
var _investigation_context_message := ""
@onready var investigation_zones = get_node_or_null("../InteractiveResidenceMarkers")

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
    _investigation_scan_remaining = maxf(0.0, _investigation_scan_remaining - _delta)
    _investigation_notice_remaining = maxf(0.0, _investigation_notice_remaining - _delta)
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
            return
    else:
        process_collection(requested)
        if not interaction_message.is_empty():
            return

    process_investigation_zone(requested)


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

    if drone.requires_repair():
        interaction_message = "[E] Recolher drone danificado"
    else:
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
    if bool(drone.get("repair_in_progress")):
        interaction_message = "Drone em manutenção"
        return

    if (
        bool(drone.get("damaged_recovery_enabled"))
        and drone.requires_repair()
    ):
        interaction_message = "Repare o drone na residência"
        return

    if bool(drone.get("charging_connected")):
        interaction_message = "Desconecte o drone do carregador"
        return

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
        # Suppress interaction hint after use V2
        if is_instance_valid(target):
            var interaction_point = target.get_node_or_null("InteractionPoint")
            if is_instance_valid(interaction_point):
                interaction_point.call("suppress_for", 0.8)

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
    call_deferred("_install_drone_diamond")
    call_deferred("_bind_investigation_decisions")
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

func process_investigation_zone(requested: bool) -> void:
    if not is_instance_valid(investigation_zones):
        return
    if requested or _investigation_scan_remaining <= 0.0:
        _nearby_investigation_id = investigation_zones.get_nearby_location(player)
        _investigation_scan_remaining = 0.25
    if _nearby_investigation_id.is_empty():
        return
    if _nearby_investigation_id == "residence_a":
        _process_nogueira_interaction(requested)
        return
    var started: bool = InvestigationMarkerState.is_started(_nearby_investigation_id)
    if requested and not started:
        active_investigation_id = _nearby_investigation_id
        _investigation_context_message = _request_investigation_context(active_investigation_id)
        _investigation_notice_remaining = 5.0
        # Only an explicit interaction can activate the marker.
        InvestigationMarkerState.mark_started(active_investigation_id)
        get_tree().call_group("investigation_marker_renderers", "_on_investigation_marker_changed", active_investigation_id)
        started = true
        investigation_started.emit(active_investigation_id)
    if _investigation_notice_remaining > 0.0 and active_investigation_id == _nearby_investigation_id and not _investigation_context_message.is_empty():
        interaction_message = _investigation_context_message
    elif not started:
        interaction_message = "[E] Investigar"

func _request_investigation_context(location_id: String) -> String:
    if location_id != "residence_a":
        return ""
    var audio = get_tree().get_first_node_in_group("residence_a_intro_audio")
    if not is_instance_valid(audio):
        return "Observe a residência."
    var callback := Callable(self, "_on_nogueira_intro_finished")
    if not audio.is_connected("investigation_intro_finished", callback):
        audio.connect("investigation_intro_finished", callback)
    return str(audio.request_investigation_intro())


func _on_nogueira_intro_finished() -> void:
    if active_investigation_id != "residence_a":
        return
    _investigation_context_message = "Verifique as redes próximas."
    _investigation_notice_remaining = 5.0


func is_investigation_context(message: String) -> bool:
    return not message.is_empty() and _investigation_notice_remaining > 0.0 and message == _investigation_context_message

func _bind_investigation_decisions() -> void:
    var service = get_node_or_null("/root/DecisionService")
    if not is_instance_valid(service):
        return
    var callback := Callable(self, "_on_investigation_decision")
    if not service.is_connected("decision_recorded", callback):
        service.connect("decision_recorded", callback)
    if not service.is_connected("outcome_resolved", callback):
        service.connect("outcome_resolved", callback)
    var restored := Callable(self, "_restore_investigation_decisions")
    if not service.is_connected("state_restored", restored):
        service.connect("state_restored", restored)
    _restore_investigation_decisions()


func _on_investigation_decision(entry: Dictionary) -> void:
    if InvestigationMarkerState.apply_decision(entry):
        get_tree().call_group("investigation_marker_renderers", "_on_investigation_marker_changed", str(entry["case_id"]))


func _restore_investigation_decisions() -> void:
    var service = get_node_or_null("/root/DecisionService")
    if not is_instance_valid(service):
        return
    for entry in service.get_history():
        _on_investigation_decision(entry)

# Nogueira immediate narrative (v1).
var _nogueira_audio: Node

func _process_nogueira_interaction(requested: bool) -> void:
    if InvestigationMarkerState.is_finished("residence_a"):
        return
    if not is_instance_valid(_nogueira_audio):
        _nogueira_audio = get_tree().get_first_node_in_group("residence_a_intro_audio")
        if not is_instance_valid(_nogueira_audio):
            if not InvestigationMarkerState.is_started("residence_a"):
                interaction_message = "[E] Investigar"
            return
        _nogueira_audio.call("bind_interaction", self)
        _nogueira_audio.connect("investigation_continued", Callable(self, "_on_nogueira_continue"))
        _nogueira_audio.connect("investigation_deferred", Callable(self, "_hide_nogueira_case_card"))
    if not bool(_nogueira_audio.call("needs_interaction")):
        if _investigation_notice_remaining > 0.0 and active_investigation_id == "residence_a":
            interaction_message = _investigation_context_message
        return
    interaction_message = "[E] Retomar investigação" if str(_nogueira_audio.get("choice_state")) == "deferred" else "[E] Investigar"
    if not requested:
        return
    var nogueira_was_started: bool = InvestigationMarkerState.is_started("residence_a")
    interaction_message = str(_nogueira_audio.call("request_investigation_intro"))
    if not bool(_nogueira_audio.get("intro_requested")):
        return
    get_tree().call_group("investigation_case_hud", "show_case", "residence_a")
    active_investigation_id = "residence_a"
    _investigation_context_message = ""
    _investigation_notice_remaining = 0.0
    if not nogueira_was_started and InvestigationMarkerState.is_started("residence_a"):
        investigation_started.emit("residence_a")

func _on_nogueira_continue() -> void:
    active_investigation_id = "residence_a"
    _investigation_context_message = "Verifique as redes próximas com o scanner."
    _investigation_notice_remaining = 5.0

func _hide_nogueira_case_card() -> void:
    get_tree().call_group("investigation_case_hud", "hide_case", "residence_a")
# Investigation case HUD V1

# Drone collectible diamond V1
func _install_drone_diamond() -> void:
    var target := get_node_or_null("../Drone") as Node3D
    if not is_instance_valid(target) or target.has_node("CollectibleDiamond"):
        return
    var marker := preload("res://scripts/ui/drone_collectible_diamond.gd").new()
    marker.name = "CollectibleDiamond"
    target.add_child(marker)
    marker.configure_drone(target)
