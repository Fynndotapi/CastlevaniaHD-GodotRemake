# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcbat_test.gd   (docs/enemies/DLL_FCbat.md)
# Values from the DLL (0x88311xxx): wake box, swoop (T = n k + 0.3, v0 = 2 d / T, drop d), fly speed / wave, room-leave blink 0.3 s, death.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcbat/fcbat"
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _bat(pos: Vector2, facing: int, target: Node2D, param := 0, hard := false) -> EnemyDllFcBat:
	var b := EnemyDllFcBat.new()
	b.position = pos
	b.facing = facing
	b.param = param
	root.add_child(b)
	b.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCbat")}, target, hard)
	return b

func _step(b: EnemyBase, n: int) -> void:
	for i in n:
		b._physics_process(1.0 / 60.0)

func _init() -> void:
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(5000, 5000)
	# 1. wait: far target -> stays; wake box dy -27..96, |dx| < 160
	var b := _bat(Vector2(100, 100), 1, t)
	_step(b, 3)
	_check("far target: still waiting", b.state == EnemyDllFcBat.S_WAIT)
	t.position = Vector2(100 + 159, 100 + 95)
	_step(b, 1)
	_check("in the wake box (dx 159, dy 95): swoop", b.state == EnemyDllFcBat.S_SWOOP, str(b.state))
	var b2 := _bat(Vector2(100, 100), 1, t)
	t.position = Vector2(100 + 160, 100 + 50)
	_step(b2, 2)
	_check("dx 160: no wake", b2.state == EnemyDllFcBat.S_WAIT)
	t.position = Vector2(100, 100 - 27)
	_step(b2, 2)
	_check("dy -27: no wake", b2.state == EnemyDllFcBat.S_WAIT)
	t.position = Vector2(100, 100 - 26)
	_step(b2, 2)
	_check("dy -26: wake", b2.state == EnemyDllFcBat.S_SWOOP)
	# 2. swoop: target 50 below, to the right; d = 50, n = 42/88, T = n 0.7 + 0.3, v0 = 2 d / T, drop d, ends at speed 90
	var b3 := _bat(Vector2(100, 100), -1, t)
	t.position = Vector2(180, 150)
	_step(b3, 2)
	var n := (50.0 - 8.0) / 88.0
	var T := n * 0.7 + 0.3
	_check("swoop time", absf(b3.swoop_t - T) < 1e-5, str(b3.swoop_t))
	_check("dir toward the player, facing follows", b3.dir == 1.0 and b3.facing == 1)
	var y0 := 100.0
	var guard := 0
	while b3.state == EnemyDllFcBat.S_SWOOP and guard < 200:
		_step(b3, 1)
		guard += 1
	_check("swoop ends in the fly state at speed 90", b3.state == EnemyDllFcBat.S_FLY and absf(b3.vel.x - 90.0) < 1e-3 and b3.vel.y == 0.0, str(b3.vel))
	_check("swoop drop ~ the vertical distance (50)", absf((b3.position.y - y0) - 50.0) < 2.5, str(b3.position.y - y0))
	_check("variant 0: sprite offset 16 after the swoop", b3.off_y == 16.0)
	# 3. fly: variant 0 bobs +-16 with a 1 s period; Hard 0.5 s / 120 px/s
	var lo := 99.0
	var hi := -99.0
	for i in 70:
		_step(b3, 1)
		lo = minf(lo, b3.off_y)
		hi = maxf(hi, b3.off_y)
	_check("variant 0 bob spans -16..16", lo < -15.0 and hi > 15.0, "%s %s" % [lo, hi])
	var bh := _bat(Vector2(100, 100), 1, t, 0, true)
	t.position = Vector2(150, 140)
	_step(bh, 2)
	_check("Hard: swoop k 0.4", absf(bh.swoop_t - (((40.0 - 8.0) / 88.0) * 0.4 + 0.3)) < 1e-5, str(bh.swoop_t))
	guard = 0
	while bh.state == EnemyDllFcBat.S_SWOOP and guard < 200:
		_step(bh, 1)
		guard += 1
	_check("Hard: fly speed 120", absf(bh.vel.x - 120.0) < 1e-3, str(bh.vel))
	# 4. variant 1: straight, no offset
	var b4 := _bat(Vector2(100, 100), 1, t, 1)
	t.position = Vector2(150, 140)
	_step(b4, 1)
	guard = 0
	while b4.state == EnemyDllFcBat.S_SWOOP and guard < 200:
		_step(b4, 1)
		guard += 1
	_step(b4, 30)
	_check("variant 1: no sprite offset", b4.off_y == 0.0 and b4.variant == 1)
	# 5. leaving the home room: blink 0.3 s, flags 0x40000008 (no hurt box), then removed
	var rooms := {"home": 1}
	var b5 := _bat(Vector2(100, 100), 1, t, 1)
	b5.room_at = func(p: Vector2) -> int: return 1 if p.x < 300.0 else 2
	t.position = Vector2(150, 140)
	_step(b5, 1)
	guard = 0
	while b5.state != EnemyDllFcBat.S_FADE and guard < 600:
		_step(b5, 1)
		guard += 1
	_check("left the room: fade state", b5.state == EnemyDllFcBat.S_FADE, str(b5.position))
	_step(b5, 1)
	_check("fade: contact only (flags 0x40000008, no hurt box)", b5.flags == 0x40000008 and b5.hurt_boxes().is_empty())
	var vis: Array = []
	for i in 30:
		_step(b5, 1)
		vis.append(b5.spr.visible)
	_check("fade blinks, then removed after ~0.3 s", b5.removed and b5.done and vis.has(true) and vis.has(false), str(vis.size()))
	# 6. hit wakes a waiting bat; death hides and removes it
	t.position = Vector2(5000, 5000)
	var b6 := _bat(Vector2(100, 100), 1, t)
	_step(b6, 2)
	b6._on_hit_alive()
	_step(b6, 1)
	_check("damaged while waiting: swoop", b6.state == EnemyDllFcBat.S_SWOOP)
	b6.kill()
	_step(b6, 1)
	_check("death: hidden at once", b6.state == EnemyDllFcBat.S_DYING and not b6.spr.visible and b6.boxes().is_empty())
	_check("death: the flame (common anim 3) plays on part 1", b6.fx != null and b6.fx.animation == "a003" and b6.fx.is_playing())
	_step(b6, 1)
	_check("death: not removed while the flame plays", not b6.removed)
	await create_timer(0.6).timeout   # 16 ticks = 0.27 s of anim time
	_step(b6, 2)
	_check("death: removed once the flame has ended", b6.removed and b6.done and not b6.fx.visible)
	# 7. EnemyParam04 row (tools/dlc_enemyparam.mjs): HP 3, ATK 18, DEF 0
	_check("stats: HP 3 / ATK 18 / DEF 0 from EnemyParam04", b6.max_hp == 3.0 and b6.atk == 18.0 and b6.def == 0.0, "%s %s %s" % [b6.max_hp, b6.atk, b6.def])
	# 8. variant from param bit 0, wait box exists
	var b7 := _bat(Vector2(100, 100), 1, t, 3)
	_check("param 3: variant 1", b7.variant == 1)
	_step(b7, 1)
	_check("wait box under the pivot", b7.boxes().size() == 1, str(b7.boxes()))
	for c in root.get_children():
		if c != t: c.queue_free()
	await process_frame
	await process_frame
	_check("no node left behind", root.get_children().size() == 1, str(root.get_child_count()))
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
