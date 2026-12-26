extends CharacterBody3D

const ANIMATION_NAME := "SleepingIdle"

var animation_player: AnimationPlayer


func _ready() -> void:
    for node in find_children(
        "*",
        "AnimationPlayer",
        true,
        false
    ):
        animation_player = node as AnimationPlayer
        break

    if animation_player == null:
        push_error("[NPC] Marcos animation player not found.")
        return

    if not animation_player.has_animation(ANIMATION_NAME):
        push_error("[NPC] Marcos sleeping animation not found.")
        return

    var animation := animation_player.get_animation(
        ANIMATION_NAME
    )

    animation.loop_mode = Animation.LOOP_LINEAR

    animation_player.play(ANIMATION_NAME)

    print("[NPC] Marcos initialized.")
    print("[NPC] Animation: ", ANIMATION_NAME)
    print("[NPC] Duration: ", animation.length)
