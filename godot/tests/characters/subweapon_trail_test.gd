# Headless test: godot --headless --path godot --script res://tests/characters/subweapon_trail_test.gd
# Knife (K-T1) and Ricochet Rock (R-T1) line trails: points while flying, colour lerp, 0.5 s keep, self-free after the owner is removed.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	await physics_frame
	var k := BelmontKnife.new()
	k.setup_knife(1, 4.0, Vector2(100, 100), 1)
	world.add_child(k)
	await physics_frame
	var r := BelmontRicochet.new()
	r.setup(4, 1, 1, 4.0, Vector2(100, 200))
	world.add_child(r)
	for i in 10:
		k.step(1.0 / 60.0)
		r.step(1.0 / 60.0)
		await physics_frame
	th.check_eq("knife trail exists", k.trail != null and is_instance_valid(k.trail), true)
	th.check_eq("knife trail has points", k.trail.pts.size() >= 2, true)
	th.check_eq("ricochet trail has points", r.trail.pts.size() >= 2, true)
	var lt: LineTrail = k.trail
	lt.clock = 1.0
	th.check_eq("old end colour alpha 0", lt.colour_at(0.5).a, 0.0)
	th.check_eq("full new colour inside 0.2 s", lt.colour_at(0.9), Color8(0x80, 0, 0, 0xB0))
	var rt: LineTrail = r.trail
	k.remove()
	r.remove()
	for i in 45:
		await physics_frame
	await process_frame
	th.check_eq("knife trail freed", is_instance_valid(lt), false)
	th.check_eq("ricochet trail freed", is_instance_valid(rt), false)
	th.finish()
