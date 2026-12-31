extends "res://scripts/interaction/interactable.gd"

const DOOR_OPEN_SOUND := preload(
    "res://assets/audio/interactions/doors/door_open.wav"
)

const DOOR_CLOSE_SOUND := preload(
    "res://assets/audio/interactions/doors/door_close.wav"
)

const CLOSE_IMPACT_TIME := 0.458

@export var door_audio_volume_db: float = -3.0
@export var door_audio_max_distance: float = 15.0

var _door_audio: AudioStreamPlayer3D


enum State {
    CLOSED,
    OPENING,
    OPEN,
    CLOSING
}

@export var opening_angle: float = 95.0
@export var movement_duration: float = 0.65

var current_state: State = State.CLOSED
var closed_angle: float = 0.0


func _ready() -> void:
    closed_angle = rotation.y


func get_interaction_prompt() -> String:
    match current_state:
        State.CLOSED:
            return "[E] Abrir porta"

        State.OPEN:
            return "[E] Fechar porta"

    return ""


func can_interact() -> bool:
    return (
        current_state == State.CLOSED
        or current_state == State.OPEN
    )


func interact() -> void:
    if not can_interact():
        return

    if current_state == State.CLOSED:
        move_door(true)
    else:
        move_door(false)


func move_door(opening: bool) -> void:
    current_state = (
        State.OPENING if opening else State.CLOSING
    )

    var target := closed_angle

    if opening:
        target += deg_to_rad(opening_angle)

    var tween := create_tween()

    tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    tween.set_trans(Tween.TRANS_SINE)
    tween.set_ease(Tween.EASE_IN_OUT)

    tween.tween_property(
        self,
        "rotation:y",
        target,
        movement_duration
    )

    if opening:
        _play_door_audio(true)
    else:
        var close_delay := maxf(
            0.0,
            movement_duration - CLOSE_IMPACT_TIME
        )

        var close_offset := maxf(
            0.0,
            CLOSE_IMPACT_TIME - movement_duration
        )

        var audio_callback := tween.parallel().tween_callback(
            _play_door_audio.bind(false, close_offset)
        )

        audio_callback.set_delay(close_delay)

    tween.finished.connect(
        func():
            current_state = (
                State.OPEN if opening else State.CLOSED
            )

            print(
                "[Door] ",
                "Opened" if opening else "Closed"
            )
    )



func _play_door_audio(
    opening: bool,
    start_offset: float = 0.0
) -> void:
    if not is_instance_valid(_door_audio):
        _door_audio = AudioStreamPlayer3D.new()
        _door_audio.name = "DoorAudio"

        _door_audio.unit_size = 2.0
        _door_audio.max_distance = door_audio_max_distance
        _door_audio.volume_db = door_audio_volume_db
        _door_audio.max_polyphony = 1
        _door_audio.autoplay = false

        add_child(_door_audio)

    _door_audio.stop()

    _door_audio.stream = (
        DOOR_OPEN_SOUND if opening else DOOR_CLOSE_SOUND
    )

    _door_audio.play(start_offset)

# Aerovex interaction point V1
@onready var _interaction_point_setup: bool = _queue_interaction_point()

func _queue_interaction_point() -> bool:
    call_deferred("_install_interaction_point")
    return true

func _install_interaction_point() -> void:
    if not is_inside_tree() or has_node("InteractionPoint"):
        return
    var point := preload("res://scripts/ui/interaction_point.gd").new()
    point.name = "InteractionPoint"
    add_child(point)
    point.configure_point(self, "door")
