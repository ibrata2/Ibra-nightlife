extends SceneTree

var failed := false
var shape := CapsuleShape3D.new()
var arena: Node3D
var space: PhysicsDirectSpaceState3D

func _initialize() -> void:
    call_deferred("run")

func check(ok: bool, label: String) -> void:
    if not ok:
        failed = true
        printerr("FAIL: ", label)

func vec(x: float, y: float, z: float) -> Vector3:
    return Vector3(x, z, y)

func make_box(p: Dictionary, label: String) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = label.validate_node_name()
    body.position = vec(p.x,p.y,p.z)
    var collider := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = vec(p.dx,p.dy,p.dz)
    collider.shape = box
    body.add_child(collider)
    arena.add_child(body)
    return body

func settle() -> void:
    await physics_frame
    await physics_frame
    await process_frame

func overlap(x: float, y: float, z: float) -> Array[Dictionary]:
    var q := PhysicsShapeQueryParameters3D.new()
    q.shape = shape
    q.transform = Transform3D(Basis.IDENTITY, vec(x,y,z))
    q.collision_mask = 1
    return space.intersect_shape(q, 32)

func ray(x: float,y: float,z: float,x2: float,y2: float,z2: float) -> Dictionary:
    return space.intersect_ray(PhysicsRayQueryParameters3D.create(vec(x,y,z), vec(x2,y2,z2),1))

func run() -> void:
    shape.radius = 0.30
    shape.height = 1.80
    var user := OS.get_cmdline_user_args()
    var dir: String = user[0] if user.size() > 0 else ProjectSettings.globalize_path("res://../")
    for venue in ["bar","disco","nightclub","hotel"]:
        var file := dir.path_join(venue + ".scene.json")
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
        if not parsed is Dictionary:
            check(false, "Could not load " + file)
            continue
        var scene: Dictionary = parsed
        arena = Node3D.new()
        root.add_child(arena)
        for p: Dictionary in scene.staticParts:
            make_box(p, String(p.n))
        var open_doors: Array[StaticBody3D] = []
        for d: Dictionary in scene.doors:
            var i := 0
            for leaf: Dictionary in d.leaves:
                open_doors.append(make_box(leaf.openBox, String(d.id) + "_open_" + str(i)))
                i += 1
        await settle()
        space = arena.get_world_3d().direct_space_state
        var side: float = float(scene.width)/2.0
        var left := ray(-side-1,0,1.1,-side+0.4,0,1.1)
        var right := ray(side+1,0,1.1,side-0.4,0,1.1)
        check(not left.is_empty() and left.collider.name == "left", venue + " left exterior wall")
        check(not right.is_empty() and right.collider.name == "right", venue + " right exterior wall")
        var ceil: float = float(scene.ceiling)
        var roof := ray(0,0,ceil+1,0,0,ceil-0.3)
        check(not roof.is_empty() and roof.collider.name == "roof", venue + " roof collision")
        var floor_hit := ray(0,0,0.8,0,0,-0.6)
        check(not floor_hit.is_empty(), venue + " solid floor")
        for d: Dictionary in scene.doors:
            var x: float = float(d.center[0])
            var y: float = float(d.center[1])
            var is_x: bool = d.wallNormal == "x"
            for offset: float in [-0.35,0.0,0.35]:
                var px: float = x+offset if is_x else x
                var py: float = y if is_x else y+offset
                var hits := overlap(px,py,1.10)
                check(hits.is_empty(), venue + " open doorway " + String(d.id) + " offset " + str(offset) + ": " + str(hits))
        for body in open_doors:
            body.queue_free()
        await settle()
        for d: Dictionary in scene.doors:
            var i := 0
            for leaf: Dictionary in d.leaves:
                make_box(leaf.closedBox, String(d.id) + "_closed_" + str(i))
                i += 1
        await settle()
        space = arena.get_world_3d().direct_space_state
        for d: Dictionary in scene.doors:
            var hits := overlap(float(d.center[0]),float(d.center[1]),1.10)
            var found := false
            for hit: Dictionary in hits:
                if String(hit.collider.name).begins_with(String(d.id) + "_closed_"):
                    found = true
            check(found, venue + " closed doorway blocks capsule " + String(d.id))
        print("PHYSICS CHECK: ",venue," – ",scene.staticParts.size()," static colliders, ",scene.doors.size()," doors")
        arena.queue_free()
        await settle()
    if failed:
        quit(1)
    else:
        print("PASS: actual Godot 3D collision queries; all four shells, floor/roof, open and closed doorways.")
        quit(0)
