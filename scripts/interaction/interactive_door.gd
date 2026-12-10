extends "res://scripts/interaction/interactable.gd"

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
