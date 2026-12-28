extends CharacterBody3D

const IDLE_ANIMATION: StringName = &"SmokingIdle"

@onready var animation_player: AnimationPlayer = (
    find_child("AnimationPlayer", true, false)
    as AnimationPlayer
)


func _ready() -> void:

    add_to_group("contact_shadow_actor")

    set_meta("contact_shadow_kind", "standing")

    if animation_player == null:
        push_warning("[NPC] AnimationPlayer not found.")
        return

    if not animation_player.has_animation(IDLE_ANIMATION):
        push_warning("[NPC] SmokingIdle animation not found.")
        print(animation_player.get_animation_list())
        return

    var animation := animation_player.get_animation(
        IDLE_ANIMATION
    )

    animation.loop_mode = Animation.LOOP_LINEAR

    animation_player.play(IDLE_ANIMATION)

    print("[NPC] Augusto initialized.")
    print("[NPC] Playing SmokingIdle.")
