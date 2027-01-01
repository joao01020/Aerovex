extends SceneTree

const Clip = preload(
    "res://scripts/environment/layout/urban_surface_clip.gd"
)


func _initialize() -> void:
    var area := Rect2(-86, -86, 108, 172)
    var cutout := Rect2(-86, -50, 28, 28)

    var sections := Clip.subtract_rect(area, cutout)

    var total_area := 0.0
    var failures := 0

    for section in sections:
        total_area += section.get_area()

        if section.intersects(cutout):
            failures += 1
            print("[FAIL] Overlapping section")

    var expected := (
        area.get_area()
        - area.intersection(cutout).get_area()
    )

    if not is_equal_approx(total_area, expected):
        failures += 1

    print("[SurfaceClip] Original area: ", area.get_area())
    print("[SurfaceClip] Remaining area: ", total_area)
    print("[SurfaceClip] Expected area: ", expected)
    print("[SurfaceClip] Failures: ", failures)

    quit(0 if failures == 0 else 1)
