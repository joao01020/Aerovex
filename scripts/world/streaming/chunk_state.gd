extends RefCounted

enum State {
    UNLOADED,
    LOADING,
    LOADED,
    ACTIVE,
    UNLOADING
}


static func is_valid_transition(
    current: int,
    target: int
) -> bool:
    match current:
        State.UNLOADED:
            return target == State.LOADING

        State.LOADING:
            return (
                target == State.LOADED
                or target == State.UNLOADED
            )

        State.LOADED:
            return (
                target == State.ACTIVE
                or target == State.UNLOADING
            )

        State.ACTIVE:
            return target == State.LOADED

        State.UNLOADING:
            return target == State.UNLOADED

    return false


static func get_state_name(state: int) -> String:
    match state:
        State.UNLOADED:
            return "UNLOADED"
        State.LOADING:
            return "LOADING"
        State.LOADED:
            return "LOADED"
        State.ACTIVE:
            return "ACTIVE"
        State.UNLOADING:
            return "UNLOADING"

    return "UNKNOWN"
