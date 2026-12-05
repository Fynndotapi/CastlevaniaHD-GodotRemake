# Original capped mover 0x82241f10 tests +0x117; uncapped 0x82316cc8 does not.
extends SceneTree
var th := TestHarness.new(self)
func _init() -> void:
	var e := EnemyBase.new()
	e.exe_terrain = EnemyTerrain.new()
	e.active = false
	e.vel = Vector2(60, 0)
	e._terrain_frame(1.0 / 60.0)
	th.check("inactive capped mover preserves position", e.position == Vector2.ZERO, str(e.position))
	e.active = true
	e.position = Vector2.ZERO
	e._terrain_frame(1.0 / 60.0)
	th.check("active capped mover advances", e.position == Vector2(1, 0), str(e.position))
	e.active = false
	e.position = Vector2.ZERO
	e.exe_terrain.uncapped = true
	e._terrain_frame(1.0 / 60.0)
	th.check("uncapped override still moves when inactive", e.position == Vector2(1, 0), str(e.position))
	e.spr.free()
	e.free()
	var n := EnemyBase.new()   # the non-terrain capped mover (same routine 0x82241f10)
	n.vel = Vector2(60, 0)
	n.active = false
	n._physics_process(1.0 / 60.0)
	th.check("inactive capped mover (no terrain) preserves position", n.position == Vector2.ZERO, str(n.position))
	n.active = true
	n._physics_process(1.0 / 60.0)
	th.check("active capped mover (no terrain) advances", n.position == Vector2(1, 0), str(n.position))
	n.spr.free()
	n.free()
	th.finish()
