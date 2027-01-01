extends RefCounted

const ATLAS = preload("res://assets/textures/environment/viela/bar_atlas.png")
const TILE := 128.0
const ATLAS_SIZE := Vector2(1024, 512)

static var shared_material: StandardMaterial3D

var surface := SurfaceTool.new()

func _init() -> void:
    if shared_material == null:
        shared_material = StandardMaterial3D.new()
        shared_material.albedo_texture = ATLAS
        shared_material.roughness = 0.82
        shared_material.cull_mode = BaseMaterial3D.CULL_BACK
        shared_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, tile: int) -> void:
    var base := Vector2(float(tile % 8), floorf(float(tile) / 8.0)) * TILE
    var uv0 := (base + Vector2(5, 5)) / ATLAS_SIZE
    var uv1 := (base + Vector2(123, 123)) / ATLAS_SIZE
    var points: Array[Vector3] = [a, b, c, d]
    var uvs: Array[Vector2] = [Vector2(uv0.x, uv1.y), uv1, Vector2(uv1.x, uv0.y), uv0]
    var indices := [0, 1, 2, 0, 2, 3]
    # Godot expects clockwise winding when viewed from the exterior.
    if (b - a).cross(c - a).dot(normal) > 0.0:
        indices = [0, 2, 1, 0, 3, 2]
    for i in indices:
        surface.set_normal(normal)
        surface.set_uv(uvs[i])
        surface.add_vertex(points[i])

func cuboid(center: Vector3, size: Vector3, tile: int) -> void:
    var a := center - size * 0.5
    var b := center + size * 0.5
    face(Vector3(a.x,a.y,a.z), Vector3(a.x,a.y,b.z), Vector3(a.x,b.y,b.z), Vector3(a.x,b.y,a.z), Vector3.LEFT,tile)
    face(Vector3(b.x,a.y,b.z), Vector3(b.x,a.y,a.z), Vector3(b.x,b.y,a.z), Vector3(b.x,b.y,b.z), Vector3.RIGHT,tile)
    face(Vector3(b.x,a.y,a.z), Vector3(a.x,a.y,a.z), Vector3(a.x,b.y,a.z), Vector3(b.x,b.y,a.z), Vector3.FORWARD,tile)
    face(Vector3(a.x,a.y,b.z), Vector3(b.x,a.y,b.z), Vector3(b.x,b.y,b.z), Vector3(a.x,b.y,b.z), Vector3.BACK,tile)
    face(Vector3(a.x,b.y,a.z), Vector3(a.x,b.y,b.z), Vector3(b.x,b.y,b.z), Vector3(b.x,b.y,a.z), Vector3.UP,tile)
    face(Vector3(a.x,a.y,b.z), Vector3(a.x,a.y,a.z), Vector3(b.x,a.y,a.z), Vector3(b.x,a.y,b.z), Vector3.DOWN,tile)

func panel(center: Vector3, width: float, height: float, direction: float, tile: int) -> void:
    var z := width * 0.5 * -direction
    var h := height * 0.5
    face(center + Vector3(0,-h,-z), center + Vector3(0,-h,z),
        center + Vector3(0,h,z), center + Vector3(0,h,-z),
        Vector3(direction, 0, 0), tile)

func tube(base: Vector3, height: float, radius_a: float, radius_b: float, tile: int) -> void:
    for i in range(8):
        var a := (float(i) + 0.5) * TAU / 8.0
        var b := a + TAU / 8.0
        var da := Vector3(cos(a), 0, sin(a))
        var db := Vector3(cos(b), 0, sin(b))
        face(base + da * radius_a, base + db * radius_a,
            base + Vector3.UP * height + db * radius_b,
            base + Vector3.UP * height + da * radius_b,
            (da + db).normalized(), tile)
        if radius_b > 0.0:
            face(base + Vector3.UP * height, base + Vector3.UP * height + da * radius_b,
                base + Vector3.UP * height + db * radius_b, base + Vector3.UP * height,
                Vector3.UP, tile)

func bottle(base: Vector3, kind: int, direction: float, height: float = 0.28) -> void:
    var radius := height * 0.16
    var body_tile := [4, 5, 6, 7][kind] as int
    var body_h := height * 0.62
    if kind == 0:
        cuboid(base + Vector3.UP * body_h * 0.5, Vector3(radius * 1.75,body_h,radius * 1.85),body_tile)
        cuboid(base + Vector3.UP * (body_h + height * 0.04), Vector3(radius * 1.35,height * 0.08,radius * 1.35),body_tile)
    else:
        tube(base,body_h,radius,radius,body_tile)
        tube(base + Vector3.UP * body_h,height * 0.12,radius,radius * 0.44,body_tile)
    tube(base + Vector3.UP * height * 0.70,height * 0.24,radius * 0.44,radius * 0.44,body_tile)
    tube(base + Vector3.UP * height * 0.94,height * 0.06,radius * 0.48,radius * 0.48,8)
    var label_x := radius * (0.875 if kind == 0 else cos(PI / 8.0)) + 0.001
    panel(base + Vector3(direction * label_x,body_h * 0.48,0), radius * 1.25,body_h * 0.55,direction,kind)

func finish(parent: Node3D, label: String) -> void:
    var visual := MeshInstance3D.new()
    visual.name = label
    visual.mesh = surface.commit()
    visual.material_override = shared_material
    visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(visual)
    print("[VielaBar] Created ", label, " | triangles: ", visual.mesh.get_faces().size() / 3)

func shelves(parent: Node3D, width: float, offset: Vector3, mirrored: bool) -> void:
    var dir := -1.0 if mirrored else 1.0
    var x := (width * 0.5 - 0.24) * -dir
    for level in range(2):
        var y := 1.51 + float(level) * 0.43
        for n in range(7):
            var kind := (n + level) % 3
            bottle(offset + Vector3(x,y,-1.05 + float(n) * 0.35),kind,dir,0.24 + float(n % 3) * 0.025)
    finish(parent,"VielaSpiritShelf")

func fridge(parent: Node3D, base: Vector3) -> void:
    # Opaque display cabinet, with a recessed front and no active lights.
    cuboid(base + Vector3(0.22,0.95,0),Vector3(0.10,1.90,0.90),9)
    cuboid(base + Vector3(0,0.08,0),Vector3(0.62,0.16,0.90),9)
    cuboid(base + Vector3(0,1.83,0),Vector3(0.62,0.14,0.90),9)
    for side in [-1.0,1.0]:
        cuboid(base + Vector3(0,0.99,side * 0.42),Vector3(0.62,1.73,0.06),9)
        cuboid(base + Vector3(-0.315,0.99,side * 0.40),Vector3(0.018,1.56,0.018),10)
    panel(base + Vector3(-0.316,1.83,0),0.80,0.10,-1.0,12)
    for level in range(4):
        var y := 0.24 + float(level) * 0.38
        cuboid(base + Vector3(-0.015,y - 0.018,0),Vector3(0.49,0.036,0.80),11)
        for n in range(6):
            bottle(base + Vector3(-0.13,y,-0.30 + float(n) * 0.12),3,-1.0,0.27)
        cuboid(base + Vector3(-0.25,y + 0.035,0),Vector3(0.025,0.025,0.80),11)
    finish(parent,"VielaBeerFridge")
    var body := StaticBody3D.new()
    body.name = "VielaBeerFridgeCollision"
    body.position = base + Vector3.UP * 0.95
    print("[VielaBar] Fridge local center: ", base)
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(0.64,1.90,0.90)
    collider.shape = shape
    body.add_child(collider)
    parent.add_child(body)

func speakers(parent: Node3D, stage_x: float, stage_z: float) -> void:
    for side in [-1.0,1.0]:
        var center := Vector3(stage_x - 0.854,0.75,stage_z + side * 1.28)
        cuboid(center,Vector3(0.010,1.03,0.31),9)
        panel(center + Vector3(-0.007,0.0,0),0.28,0.98,-1.0,13)
        panel(center + Vector3(-0.008,-0.45,0),0.10,0.035,-1.0,14)
    finish(parent,"VielaSpeakerGrilles")

func cup(base: Vector3, height: float, radius: float, brand: bool = false) -> void:
    # Open top and solid base; subtle baked glass tint, no alpha sorting.
    var bottom_radius := radius * 0.82
    var rim := 0.003
    var inside := radius - rim
    var inner_bottom := bottom_radius - rim
    var inner_y := 0.006
    for i in range(10):
        var a := float(i) * TAU / 10.0
        var b := float(i + 1) * TAU / 10.0
        var da := Vector3(cos(a), 0, sin(a))
        var db := Vector3(cos(b), 0, sin(b))
        var normal := (da + db).normalized()
        var tile := 16 if i % 3 != 0 else 17
        face(base + da * bottom_radius, base + db * bottom_radius,
            base + Vector3.UP * height + db * radius,
            base + Vector3.UP * height + da * radius, normal, tile)
        face(base + Vector3.UP * inner_y + da * inner_bottom,
            base + Vector3.UP * height + da * inside,
            base + Vector3.UP * height + db * inside,
            base + Vector3.UP * inner_y + db * inner_bottom,
            -normal, 18)
        face(base + Vector3.UP * height + da * inside,
            base + Vector3.UP * height + da * radius,
            base + Vector3.UP * height + db * radius,
            base + Vector3.UP * height + db * inside, Vector3.UP, 17)
        face(base + Vector3.UP * inner_y,
            base + Vector3.UP * inner_y + da * inner_bottom,
            base + Vector3.UP * inner_y + db * inner_bottom,
            base + Vector3.UP * inner_y, Vector3.UP, 18)
    if brand:
        panel(base + Vector3(-radius * 0.94 - 0.001,height * 0.53,0),
            radius * 0.95,height * 0.32,-1.0,19)

func bar_glasses(parent: Node3D, center_x: float, offset: Vector3, mirrored: bool) -> void:
    var x := -center_x if mirrored else center_x
    # Group clean glasses at the ends, with a large clear preparation area.
    for i in range(3):
        cup(offset + Vector3(x,1.18,-1.43 + float(i) * 0.115),0.10,0.043,i == 1)
    for i in range(3):
        cup(offset + Vector3(x,1.18,1.05 + float(i) * 0.13),0.145,0.037,i == 1)
    finish(parent,"VielaBarGlasses")
