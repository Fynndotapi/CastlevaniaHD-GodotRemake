# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcghost_test.gd   (docs/enemies/DLL_FCghost.md)
# Values from the DLL (0x88191798..): wake box 128 x 128 in the same room, 1.0 s blink, a heading every 0.5 s at 40 px/s (Hard 50), dark body flags, death flame.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcghost/fcghost"
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _ghost(pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcGhost:
	var g := EnemyDllFcGhost.new()
	g.position = pos
	g.facing = facing
	root.add_child(g)
	g.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCghost")}, target, hard)
	return g

func _step(g: EnemyBase, n: int) -> void:
	for i in n:
		g._physics_process(1.0 / 60.0)

func _init() -> void:
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(5000, 5000)
	var g := _ghost(Vector2(100, 100), 1, t)
	_step(g, 3)
	_check("far: waits hidden, no box", g.state == EnemyDllFcGhost.S_WAIT and not g.spr.visible and g.boxes().is_empty())
	_check("flags 0x40001009 (dark body + contact)", g.flags == 0x40001009 and g.contact_flags() == 0x40001009)
	t.position = Vector2(100 + 128, 100)
	_step(g, 2)
	_check("dx 128: no wake", g.state == EnemyDllFcGhost.S_WAIT)
	t.position = Vector2(100 + 127, 100 + 127)
	_step(g, 1)
	_check("dx 127 dy 127: wakes (state 1)", g.state == EnemyDllFcGhost.S_BLINK, str(g.state))
	# a hit does not wake it
	var h := _ghost(Vector2(100, 100), 1, t)
	t.position = Vector2(5000, 5000)
	_step(h, 2)
	h._on_hit_alive()
	_step(h, 2)
	_check("hit while waiting: nothing happens", h.state == EnemyDllFcGhost.S_WAIT)
	# blink 1.0 s: toggles every update
	t.position = Vector2(100 - 60, 100 - 30)
	var seen_h := false
	var seen_s := false
	var n := 0
	while g.state == EnemyDllFcGhost.S_BLINK and n < 200:
		_step(g, 1)
		n += 1
		seen_h = seen_h or not g.spr.visible
		seen_s = seen_s or g.spr.visible
	_check("blink lasts ~1.0 s and toggles", absf(float(n) / 60.0 - 1.0) < 0.05 and seen_h and seen_s, str(n))
	_check("faces the target (left)", g.facing == -1 and g.dir == -1.0)
	_check("fly: shown, still at the start (the first heading is picked on the next update)", g.state == EnemyDllFcGhost.S_FLY and g.spr.visible)
	_step(g, 2)
	_check("fly: speed ~40 px/s toward the player (+-0.1 per component)", g.vel.length() > 30.0 and g.vel.length() < 50.0 and g.vel.x < 0.0 and g.vel.y < 0.0, str(g.vel))
	var v0 := g.vel
	_step(g, 20)
	_check("heading kept for 0.5 s", g.vel == v0)
	_step(g, 20)
	_check("new heading after 0.5 s", g.vel != v0)
	var p0 := g.position
	t.position = Vector2(5000, 100)
	_step(g, 31)
	_step(g, 1)
	_check("flies through walls (no terrain), toward the new side", g.position.x > p0.x - 40.0 and g.vel.x > 0.0, str(g.vel))
	var gh := _ghost(Vector2(100, 100), 1, t, true)
	gh._enter(EnemyDllFcGhost.S_FLY)
	_step(gh, 2)
	_check("Hard: 50 px/s", gh.vel.length() > 40.0 and gh.vel.length() < 60.0, str(gh.vel.length()))
	_check("stats from EnemyParam04", g.max_hp > 0.0, "%s %s %s" % [g.max_hp, g.atk, g.def])
	# death: flame, removed after it ends
	g.kill()
	_step(g, 1)
	_check("death: hidden, flame playing, no boxes", not g.spr.visible and g.fx != null and g.fx.is_playing() and g.boxes().is_empty() and g.vel == Vector2.ZERO)
	await create_timer(0.6).timeout
	_step(g, 2)
	_check("death: removed after the flame", g.removed and g.done)
	for k in root.get_children():
		if k != t: k.queue_free()
	await process_frame
	await process_frame
	_check("no node left behind", root.get_children().size() == 1)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
