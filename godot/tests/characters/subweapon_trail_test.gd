# Headless test: godot --headless --path godot --script res://tests/characters/subweapon_trail_test.gd
# Knife (K-T1) and Ricochet Rock (R-T1) line trails: points while flying, colour lerp, 0.5 s keep, self-free after the owner is removed.
extends SceneTree
var fails := 0

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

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
	_eq("knife trail exists", k.trail != null and is_instance_valid(k.trail), true)
	_eq("knife trail has points", k.trail.pts.size() >= 2, true)
	_eq("ricochet trail has points", r.trail.pts.size() >= 2, true)
	var lt: LineTrail = k.trail
	lt.clock = 1.0
	_eq("old end colour alpha 0", lt.colour_at(0.5).a, 0.0)
	_eq("full new colour inside 0.2 s", lt.colour_at(0.9), Color8(0x80, 0, 0, 0xB0))
	var rt: LineTrail = r.trail
	k.remove()
	r.remove()
	for i in 45:
		await physics_frame
	await process_frame
	_eq("knife trail freed", is_instance_valid(lt), false)
	_eq("ricochet trail freed", is_instance_valid(rt), false)
	print("subweapon_trail_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
