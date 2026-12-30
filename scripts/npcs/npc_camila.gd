extends CharacterBody3D

const IDLE_ANIMATION: StringName = &"SittingIdle"

@onready var animation_player: AnimationPlayer = (
    find_child("AnimationPlayer", true, false)
    as AnimationPlayer
)


func _ready() -> void:

    add_to_group("contact_shadow_actor")

    set_meta("contact_shadow_kind", "sitting")


    if animation_player == null:
        push_warning("[NPC] Camila AnimationPlayer not found.")
        return

    if not animation_player.has_animation(IDLE_ANIMATION):
        push_warning("[NPC] SittingIdle not found.")
        print(animation_player.get_animation_list())
        return

    var animation := animation_player.get_animation(
        IDLE_ANIMATION
    )

    animation.loop_mode = Animation.LOOP_LINEAR

    animation_player.play(IDLE_ANIMATION)
    animation_player.advance(0.0)

    print("[NPC] Camila initialized.")
    print("[NPC] Playing SittingIdle.")
    print("[NPC] Duration: ", animation.length)
    print("[NPC] Tracks: ", animation.get_track_count())
