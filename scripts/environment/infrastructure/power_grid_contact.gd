extends StaticBody3D
## Contact events enter through the drone's existing physics callback.
var grid: Node3D
var element_id: int = -1
var pole: bool = false
var last_contact_ms: int = -10000
var disabled: bool = false
var last_tier: int = -1

func queue_drone_contact(speed: float, position_value: Vector3, motion: Vector3) -> void:
    if disabled or pole or speed < 2.0 or not is_instance_valid(grid):
        return
    var now := Time.get_ticks_msec()
    var tier := 1 if speed >= 10.0 else 0
    if now - last_contact_ms < 250 and tier <= last_tier:
        return
    last_contact_ms = now
    last_tier = tier
    grid.call_deferred("receive_contact", pole, element_id, speed, position_value, motion)
