extends RefCounted

signal state_changed(previous: int, current: int)

enum State {
    DISARMED,
    ARMED,
    FLYING,
    DESTROYED
}

var current: State = State.DISARMED


func transition_to(next: State) -> bool:
    if current == next:
        return true

    if not can_transition_to(next):
        return false

    var previous := current
    current = next

    state_changed.emit(previous, current)

    return true


func can_transition_to(next: State) -> bool:
    match current:
        State.DISARMED:
            return next in [
                State.ARMED,
                State.DESTROYED
            ]

        State.ARMED:
            return next in [
                State.DISARMED,
                State.FLYING,
                State.DESTROYED
            ]

        State.FLYING:
            return next in [
                State.ARMED,
                State.DESTROYED
            ]

        State.DESTROYED:
            return false

    return false


func motors_enabled() -> bool:
    return current in [
        State.ARMED,
        State.FLYING
    ]


func is_flying() -> bool:
    return current == State.FLYING


func get_status() -> String:
    return State.keys()[current]


func reset() -> void:
    var previous := current
    current = State.DISARMED

    if previous != current:
        state_changed.emit(previous, current)
