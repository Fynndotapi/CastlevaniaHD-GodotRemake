# Headless: godot --headless --path godot --script res://tests/enemies/edge_ribbon_test.gd
# Edge ribbon 0x82234d08 (EdgeRibbon) fed by Yorick's kicked skull (docs/enemies/succ.md "Skull trail"): segments position -+ 3 x the velocity normal,
# kept 0.1 s at the new colours, faded over 0.1 s, then dropped; the ribbon frees itself when empty, also after the skull is gone.
extends SceneTree

var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _init() -> void:
	var root := Node2D.new()
	get_root().add_child(root)
	var k := EnemyYorickSkull.new()
	k.position = Vector2(100, 100)
	k.is_solid = func(_p: Vector2) -> bool: return false
	root.add_child(k)
	k.state = 1
	k.launch(Vector2(200, 0), EnemyYorickSkull.M_KICK)
	for i in 3:
		k.step(1.0 / 60.0)
	var r: EdgeRibbon = k.ribbon
	var ok := r != null and r.segs.size() == 3
	if ok:
		var s: Array = r.segs[-1]
		var d := k.vel.normalized()
		ok = (s[0] - k.position).is_equal_approx(Vector2(d.y, -d.x) * 3.0) and (s[1] - k.position).is_equal_approx(-Vector2(d.y, -d.x) * 3.0)
	_check("kicked skull feeds a ribbon: one edge pair per Think, +-3 across the motion", ok, str(r.segs.size() if r else -1))
	_check("mode 1 colours: grey 0xa0a0a0, alpha a0 -> 0", r != null and r.c0.is_equal_approx(EdgeRibbon.rgba(0xa0a0a0a0)) and r.c1.a == 0.0)
	# toss (mode 0): no feed, and a later launch starts a new ribbon
	k.launch(Vector2(-50, -50), EnemyYorickSkull.M_TOSS)
	k.step(1.0 / 60.0)
	_check("a launch drops the handle; a toss feeds nothing", k.ribbon == null)
	# the old ribbon frees itself 0.2 s after its last segment
	k.queue_free()
	for i in 20:
		r._physics_process(1.0 / 60.0)
	await process_frame
	_check("the ribbon frees itself once every segment is older than hold + fade", not is_instance_valid(r) or r.is_queued_for_deletion())
	print("FAILS: ", fails)
	quit(1 if fails else 0)
