# Headless test: godot --headless --path godot --script res://tests/characters/simon_fireball_test.gd
# Simon fix list SI-F1 / S1 / D1 (docs/characters/simon.md, 2026-11-16): the Vampire Killer fireball ends like its timeout (stop, hit off, fire end, free at the
# anim's end) on the first enemy, a breakable shot, a solid tile at its point and a guard region; the flying part is mirrored when it flies right (art faces left),
# the fire end at random; the shot lives on when its owner is removed.
extends SceneTree
class FCandle extends Node2D:
	var broken := false
	func hurt_rect() -> Rect2: return Rect2(position - Vector2(8, 16), Vector2(16, 32))
	func take_hit(_p: float, _by) -> void: broken = true

var fails := 0

class Brk extends Node2D:
	var dead := false
	var got := 0
	func hurt_rect() -> Rect2:
		return Rect2(position - Vector2(10, 10), Vector2(20, 20))
	func take_player_hit(_p: float, _f: int, _from: Vector2, _k := false) -> float:
		got += 1
		return 0.0

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _mk(facing: int, at: Vector2, h: StageHit) -> SimonFireball:
	var f := SimonFireball.new()
	f.setup_fireball(facing, 5.0, at, 0)
	f.stage_hit = h
	f.tile_type = func(p: Vector2) -> int: return BelmontShot.contact_type(h, p)
	root.add_child(f)
	return f

func _run(f: SimonFireball, n: int) -> void:
	for i in n:
		if is_instance_valid(f) and not f.dead:
			f.step(1.0 / 60.0)

func _init() -> void:
	await physics_frame
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for ty in range(20, 30):
		h.data[(ty * h.w + 10) * 2 + 1] = 3   # wall column x 160
	# SI-D1: the flying part is mirrored when flying right, plain when flying left
	var r := _mk(1, Vector2(0, 400), h)
	var l := _mk(-1, Vector2(300, 400), h)
	_eq("SI-D1 fly: mirrored when flying right, plain when flying left", [r.spr.flip_h, l.spr.flip_h], [true, false])
	# SI-F1: enemy hit ends it like the timeout
	r.on_hit(null)
	_eq("enemy: stopped, hit off, fire end", [r.vel, r.harmful, r.phase, r.anim_done], [Vector2.ZERO, false, 2, false])
	_run(r, 40)
	_eq("fire end ran out: removed", not is_instance_valid(r) or r.dead, true)
	# tile at its point: wall at x 160 (spawn at 100 + 0 + 50 = 50 .. flies 150 px/s)
	var t := _mk(1, Vector2(0, 400), h)
	_run(t, 30)
	_eq("flies free before the wall", [t.phase, t.vel.x > 0.0], [0, true])
	_run(t, 40)
	_eq("wall tile ends it (phase 2, stopped, harmless)", [t.phase, t.vel, t.harmful], [2, Vector2.ZERO, false])
	# guard region
	var g := _mk(1, Vector2(0, 400), h)
	g._on_solid()
	_eq("guard region ends it", g.phase, 2)
	# once: a second end does not restart the anim / sound
	var k := _mk(-1, Vector2(300, 400), h)
	k._burn()
	var before := k._step
	k._burn()
	_eq("end runs once", k._step, before)
	# BS-I-1: a candle sends the shot message 2: the fireball burns out on the first candle it breaks (second 30 px further unbroken)
	var csp := CharacterSpells.new()
	var cf := _mk(1, Vector2(0, 300), h)
	var ca := FCandle.new(); ca.position = Vector2(cf.position.x + 20, cf.position.y)
	var cb := FCandle.new(); cb.position = Vector2(ca.position.x + 30, cf.position.y)
	for i in 30:
		if cf.dead or cf.phase == 2:
			break
		cf.step(1.0 / 60.0)
		if not cf.hit_rects().is_empty():
			csp.break_candles(cf, cf.hit_rects(), [ca, cb])
	_eq("candle: first broken, fire end with v = 0, second unbroken", [ca.broken, cf.phase, cf.vel, cb.broken], [true, 2, Vector2.ZERO, false])
	# timeout still 1.0 s
	var to := _mk(-1, Vector2(300, 100), h)
	_run(to, 59)
	_eq("timeout: still flying at 59 frames", to.phase, 0)
	_run(to, 3)
	_eq("timeout: fire end at 1.0 s", to.phase, 2)
	# fire end mirror is random: both cases appear
	var seen := {}
	for i in 40:
		var q := _mk(-1, Vector2(300, 100), h)
		q._burn()
		seen[q.spr.flip_h] = true
		q.queue_free()
	_eq("fire end mirrored at random (both values seen)", seen.size(), 2)
	# breakable enemy shot (rule 9): the fireball breaks it and burns out there
	var world := Node2D.new()
	root.add_child(world)
	var host := CharacterSpells.new()
	host.world = world
	var so := StageObjects.new()
	host.stage = so
	world.add_child(host)
	var b := Brk.new()
	b.position = Vector2(300, 100)
	world.add_child(b)
	so.bones = [b]
	await physics_frame
	var fb := SimonFireball.new()
	fb.setup_fireball(-1, 5.0, Vector2(298, 101), 0)
	fb.position = Vector2(299, 100)
	host._add_shot(fb, 9, 0.0)
	await physics_frame
	await physics_frame
	_eq("breakable shot hit and the fireball burns out", [b.got > 0, fb.phase], [true, 2])
	# outlives its owner
	var owner := Node2D.new()
	root.add_child(owner)
	var o := _mk(1, Vector2(0, 100), h)
	o.thrower = owner
	owner.free()
	_run(o, 10)
	_eq("owner removed: the shot flies on", [is_instance_valid(o), o.phase, o.vel.x], [true, 0, 150.0])
	print("simon_fireball_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
