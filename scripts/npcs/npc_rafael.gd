extends CharacterBody3D

const IDLE_ANIMATION: StringName = &"PhoneVoiceMessage"

@onready var animation_player: AnimationPlayer = (
    find_child("AnimationPlayer", true, false)
    as AnimationPlayer
)


func _ready() -> void:
    if animation_player == null:
        push_warning("[NPC] Rafael AnimationPlayer not found.")
        return

    if not animation_player.has_animation(IDLE_ANIMATION):
        push_warning("[NPC] PhoneVoiceMessage animation not found.")
        print(animation_player.get_animation_list())
        return

    var animation := animation_player.get_animation(
        IDLE_ANIMATION
    )

    animation.loop_mode = Animation.LOOP_LINEAR

    animation_player.play(IDLE_ANIMATION)

    print("[NPC] Rafael initialized.")
    print("[NPC] Playing PhoneVoiceMessage.")
