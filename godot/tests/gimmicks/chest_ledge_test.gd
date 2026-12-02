# Headless test: godot --headless --path godot --script res://tests/gimmicks/chest_ledge_test.gd
# Stage00 chest at (670,1550) stands on a type 0x01 thin ledge (tiles 40..43, row 97). docs/STAGES.md type table.
extends SceneTree
var th := TestHarness.new(self)


func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	th.check("ledge tile is type 0x01", hit.type_at(670 >> 4, 1552 >> 4) == 0x01)
	th.check("ledge top is a one-way floor", hit.oneway_floor(670, 1552))
	th.check("ledge is not solid from the side/below", not hit.solid(670, 1560))
	GameInput.setup()
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.fx = 664; p.fy = 1500; p.position = Vector2(p.fx, p.fy); p.on_ground = false
	for i in 90: await physics_frame
	th.check("player dropped onto the ledge stands on it", p.on_ground and absf(p.fy - 1552) < 1.5, "fy=%.1f ground=%s" % [p.fy, p.on_ground])
	th.finish()
