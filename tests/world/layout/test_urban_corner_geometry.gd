extends SceneTree

const Geometry = preload(
    "res://scripts/environment/layout/urban_corner_geometry.gd"
)


func _initialize() -> void:
    var passed := 0
    var failed := 0

    for center in Geometry.TARGET_BLOCKS:
        var polygons := Geometry.get_pavement_polygons(center)
        var valid := not polygons.is_empty()

        for polygon in polygons:
            var indices := Geometry2D.triangulate_polygon(
                polygon
            )

            if indices.is_empty():
                valid = false

        if valid:
            passed += 1
            print("[PASS] Pavement geometry: ", center)
        else:
            failed += 1
            print("[FAIL] Pavement geometry: ", center)

    print(
        "[UrbanCornerGeometry] Passed: ", passed,
        " | Failed: ", failed
    )

    quit(0 if failed == 0 else 1)
