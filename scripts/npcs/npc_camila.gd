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

# Aerovex named NPC conversation V2
@onready var _named_conversation_setup: bool = _queue_named_conversation_bubble()

func _queue_named_conversation_bubble() -> bool:
    call_deferred("_install_named_conversation_bubble")
    return true

func _install_named_conversation_bubble() -> void:
    if not is_inside_tree() or has_node("ConversationBubble"):
        return
    var bubble := preload("res://scripts/ui/npc_conversation_marker.gd").new()
    bubble.name = "ConversationBubble"
    add_child(bubble)
    bubble.configure_npc(self)
