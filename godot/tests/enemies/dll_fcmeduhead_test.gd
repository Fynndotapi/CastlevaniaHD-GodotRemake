# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcmeduhead_test.gd   (docs/enemies/DLL_FCmeduhead.md)
# Values from the DLL (0x88811588..0x88811fb0): edge snap + wait distance / 45, 1 s blink-in at 90 px/s, weave 48 px period 2.0 (Hard 1.5), flags per state, far-edge respawn, death flame.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcmeduhead/fcmeduhead"
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _head(pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcMeduhead:
	var g := EnemyDllFcMeduhead.new()
	g.position = pos
	g.facing = facing
	g.has_zone = true
	g.zone_rect = Rect2(100, 200, 450, 100)   # x 100..550, y 200..300
	root.add_child(g)
	g.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCmeduhead")}, target, hard)
	return g

func _step(g: EnemyBase, n: int) -> void:
	for i in n:
		g._physics_process(1.0 / 60.0)

func _init() -> void:
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(5000, 5000)
	var g := _head(Vector2(145, 250), 1, t)
	_step(g, 1)
	_check("state 0: snapped to the left edge (x 100), flies right, hidden, no boxes", g.state == EnemyDllFcMeduhead.S_WAIT and g.position.x == 100.0 and g.dir == 1.0 and not g.spr.visible and g.boxes().is_empty(), str(g.position))
	_check("wait = (145 - 100) / 45 = 1 s", absf(g.limit - 1.0) < 0.001, str(g.limit))
	_check("anim held (record speed 0), contact-only flags", g.spr.speed_scale == 0.0 and g.flags == 0x40000008)
	var n := 0
	while g.state == EnemyDllFcMeduhead.S_WAIT and n < 200:
		_step(g, 1)
		n += 1
	_check("wait lasts ~1 s", absf(float(n) / 60.0 - 1.0) < 0.06, str(n))
	var x0 := g.position.x
	_step(g, 2)
	_check("state 1: 90 px/s toward the right at once", g.state == EnemyDllFcMeduhead.S_IN and absf(g.vel.x - 90.0) < 0.01 and g.position.x > x0)
	var seen_h := false
	var seen_s := false
	var m := 0
	while g.state == EnemyDllFcMeduhead.S_IN and m < 200:
		_step(g, 1)
		m += 1
		seen_h = seen_h or not g.spr.visible
		seen_s = seen_s or g.spr.visible
	_check("blink-in lasts ~1 s and toggles", absf(float(m) / 60.0 - 1.0) < 0.06 and seen_h and seen_s, str(m))
	_step(g, 1)
	_check("state 2: visible, hurt + contact + petrify (0x40008009)", g.state == EnemyDllFcMeduhead.S_FLY and g.spr.visible and g.flags == 0x40008009 and g.contact_flags() == 0x40008009)
	_step(g, 2)
	_check("fly: hurt box present, offset within +-48", not g.hurt_boxes().is_empty() and absf(g.off_y) <= 48.0)
	var lo := 0.0
	var hi := 0.0
	for i in 120:
		_step(g, 1)
		lo = minf(lo, g.off_y)
		hi = maxf(hi, g.off_y)
	_check("weave reaches +-48 within one period (2 s)", lo < -46.0 and hi > 46.0, "%.1f %.1f" % [lo, hi])
	var gh := _head(Vector2(145, 250), 1, t, true)
	_check("Hard period 1.5", gh._period() == 1.5)
	# past the far edge: state 3, blink 0.3 s, respawn on a side at a y in the zone, state 1
	g.position.x = 551.0
	_step(g, 1)
	_check("past the right edge: state 3", g.state == EnemyDllFcMeduhead.S_OUT)
	var k := 0
	while g.state == EnemyDllFcMeduhead.S_OUT and k < 60:
		_step(g, 1)
		k += 1
	_check("blink-out ~0.3 s", absf(float(k) / 60.0 - 0.3) < 0.06, str(k))
	_check("respawned at a zone edge, y in the zone, back in state 1, hidden", (absf(g.position.x - 100.0) < 3.0 or absf(g.position.x - 550.0) < 3.0) and g.position.y >= 200.0 and g.position.y <= 300.0 and g.state == EnemyDllFcMeduhead.S_IN)
	_check("stats from EnemyParam04", g.max_hp > 0.0, "%s %s %s" % [g.max_hp, g.atk, g.def])
	# death: flame, removed after it ends
	g.kill()
	_step(g, 1)
	_check("death: hidden, flame playing, no boxes, still", not g.spr.visible and g.fx != null and g.fx.is_playing() and g.boxes().is_empty() and g.vel == Vector2.ZERO)
	await create_timer(0.6).timeout
	_step(g, 2)
	_check("death: removed after the flame", g.removed and g.done)
	for k2 in root.get_children():
		if k2 != t: k2.queue_free()
	await process_frame
	await process_frame
	_check("no node left behind", root.get_children().size() == 1)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
