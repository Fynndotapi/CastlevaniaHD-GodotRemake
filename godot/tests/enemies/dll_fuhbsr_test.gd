# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fuhbsr_test.gd   (docs/enemies/DLL_FuHbsr.md)
# Values from the DLL (0x893115b0 .. 0x893119a0): param decode, wait 2 s (Hard 1), flame anim by mode, hold 0.9 / 0.6 / 0.4 s, region from the current frame's first box turned by the orientation,
# percent attack 20 % (Hard 40 %), spawn drop (2 px while airborne, then 8 px along the flame direction), keeps erupting after death (the DLL death slots are stubs).
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_hibashira/hibashira"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: EnemyBase, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _p(pos: Vector2, param := 0, hard := false, hit: StageHit = null) -> EnemyDllFuHbsr:
	var e := EnemyDllFuHbsr.new()
	e.position = pos
	e.param = param
	e.hit = hit
	root.add_child(e)
	e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuHbsr")}, null, hard)
	return e

func _flame(e: EnemyDllFuHbsr) -> void:   # run until the flame is up, show step 7 (box 16 x 56), one more update
	var g := 0
	while e.state != EnemyDllFuHbsr.S_FLAME and g < 400:
		_step(e, 1)
		g += 1
	e.spr.frame = 7
	_step(e, 1)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(190, 216):
		hit.set_type(tx, 40, 3)   # floor row y 640
	# 1. param decode: 0x30523 = start 0.3 s, wait 0.5 s, orientation 2, mode 3
	var a := _p(Vector2(3200, 600), 0x30523)
	_step(a, 1)
	_check("param 0x30523: mode 3, orientation 2, wait 0.5, start 0.3", a.mode == 3 and a.orient == 2 and absf(a.t_wait - 0.5) < 1e-5 and absf(a.t_start - 0.3) < 1e-5, "%d %d %f %f" % [a.mode, a.orient, a.t_wait, a.t_start])
	_check("orientation 2: node turned +90 deg (game -90), hidden at first", absf(a.rotation - PI * 0.5) < 1e-5 and not a.spr.visible)
	var b := _p(Vector2(3200, 600), 0)
	_step(b, 1)
	_check("param 0: wait 2, power 20 percent, flags 0x30101", b.t_wait == 2.0 and b.power == 20.0 and b.flags == 0x30101 and b.contact_flags() == 0x30101)
	var h := _p(Vector2(3200, 600), 0, true)
	_step(h, 1)
	_check("Hard: wait 1, power 40", h.t_wait == 1.0 and h.power == 40.0)
	# 2. timeline of param 0: no start delay (state 1 after one update), erupts when the clock passes 2 s
	_step(b, 118)
	_check("no flame before 2 s", not b.spr.visible and b.state == EnemyDllFuHbsr.S_WAIT)
	_step(b, 5)
	_check("flame after 2 s: visible, state 2, anim 0..2", b.spr.visible and b.state == EnemyDllFuHbsr.S_FLAME and b.flame_anim >= 0 and b.flame_anim <= 2, str(b.flame_anim))
	# 3. fixed modes: 1 -> anim 2, 2 -> anim 1, 3 -> anim 0
	for m in [1, 2, 3]:
		var q := _p(Vector2(3200, 600), m | 0x0100)   # wait 0.1 s
		_step(q, 10)
		_check("mode %d -> anim %d" % [m, 3 - m], q.flame_anim == 3 - m and q.state == EnemyDllFuHbsr.S_FLAME, str(q.flame_anim))
	# 4. hold: anim 2 (30 px) 0.4 s, then hidden and waiting again
	var c := _p(Vector2(3200, 600), 0x0101)   # mode 1 (anim 2), wait 0.1 s, no start delay
	_step(c, 8)
	_check("anim 2 flame up", c.state == EnemyDllFuHbsr.S_FLAME and c.spr.visible)
	_step(c, 22)
	_check("still held at 0.37 s", c.state == EnemyDllFuHbsr.S_FLAME)
	_step(c, 4)
	_check("hidden after 0.4 s", c.state == EnemyDllFuHbsr.S_WAIT and not c.spr.visible)
	# 5. region: first box of the current frame; set a frame with a box by hand. Orientation 0 -> above the object; 2 -> to the right (rotated like the sprite)
	var d := _p(Vector2(3200, 600), 0x0100)
	_step(d, 8)
	d.spr.frame = 7   # anim 0 step 7 = OPD frame 7, box (-8, -56, 16, 56)
	_step(d, 1)
	var fb: Array = HitCheck.frame_boxes(d.sf, d.spr.animation, d.spr.frame)
	_check("region on, equals the frame box", d.region_on and not fb.is_empty() and d.region == Rect2(d.position.x + fb[0].x, d.position.y + fb[0].y, fb[0].w, fb[0].h), str(d.region))
	var pl := Rect2(3200 - 4, 600 - 60, 8, 39)
	_check("touch: percent damage, power 20 % of 300 = 60 (Hard 40 %)", d.contact_damage(pl, 5.0, 5.0, 300.0) == 60.0, str(d.contact_damage(pl, 5.0, 5.0, 300.0)))
	var e := _p(Vector2(3200, 600), 0x0123)   # orientation 2, mode 3 (anim 0, the tall flame: mode 0 picks a random height)
	_flame(e)
	_check("orientation 2: region extends to the right of the object (x > 3200), 16 px tall", e.region_on and e.region.position.x >= 3200.0 - 0.01 and e.region.size.y == 16.0 and e.region.size.x > 50.0, str(e.region))
	var f := _p(Vector2(3200, 600), 0x0110)   # orientation 1: down
	_flame(f)
	_check("orientation 1: region below the object", f.region_on and f.region.position.y >= 600.0 - 0.01, str(f.region))
	var g := _p(Vector2(3200, 600), 0x0130)   # orientation 3: left
	_flame(g)
	_check("orientation 3: region left of the object", g.region_on and g.region.end.x <= 3200.0 + 0.01, str(g.region))
	# 6. spawn drop: orientation 0 falls 2 px per call while airborne, then 8 px up; orientations 1 / 2 / 3 shift 8 px at once
	var k := _p(Vector2(3200, 634), 0, false, hit)
	_step(k, 1)
	_check("drop: airborne 6 px over the floor -> +2 per call", k.position.y == 636.0 and not k.drop_fin, str(k.position))
	var m := _p(Vector2(3200, 637), 0, false, hit)   # feet probe (y + 2) reaches the floor row after one call: host +0x126 starts at 1, so the first call still moves 2 px, the resolve then sees the ground and the next call finishes
	var n_m := 0
	while not m.drop_fin and n_m < 6:
		_step(m, 1)
		n_m += 1
	_check("drop: registered 4 x 4 rect, on the ground -> done within 2 calls, 8 px up from the floor surface, lists cleared (vt+0x12c(1))", m.drop_fin and n_m <= 3 and m.position.x == 3200.0 and m.position.y >= 630.0 and m.position.y <= 632.5 and not m.terrain.registered, "%s %d reg %s" % [m.position, n_m, m.terrain.registered])
	var o1 := _p(Vector2(3200, 600), 0x10)
	var o2 := _p(Vector2(3200, 600), 0x20)
	var o3 := _p(Vector2(3200, 600), 0x30)
	_step(o1, 1)
	_step(o2, 1)
	_step(o3, 1)
	_check("drop 8 px along the flame: down / right / left", o1.position == Vector2(3200, 608) and o2.position == Vector2(3208, 600) and o3.position == Vector2(3192, 600), "%s %s %s" % [o1.position, o2.position, o3.position])
	# 7. death (0x82246df0 -> wrapper vt+0x98 0x82254578: rewards + DLL vt+0x80 stub): the pillar keeps its cycle, its boxes and still takes hits
	var z := _p(Vector2(3200, 600), 0x0100)
	_step(z, 8)
	z.kill()
	_step(z, 1)
	_check("death: not removed, killed once, the DLL goes on", not z.removed and z.killed and z.dead_hits and z.state != z.dying_state)
	var erupted := false
	for i in 120:
		_step(z, 1)
		if z.state == EnemyDllFuHbsr.S_FLAME and z.spr.visible:
			erupted = true
			break
	z.spr.frame = 7   # a frame with a box (the sprite does not advance under manual stepping)
	_step(z, 1)
	var zpl := Rect2(3200 - 4, 600 - 60, 8, 39)
	_check("after death it still erupts, registers its body box and DLL region, and hurts", erupted and not z.boxes().is_empty() and z.region_on and z.contact_damage(zpl, 5.0, 5.0, 300.0) > 0.0, "%s %d %s" % [erupted, z.boxes().size(), z.region_on])
	_check("a hit on the dead pillar still connects (damage, no second death)", z.receive_hit(50.0, 0) > 0.0 and not z.removed and z.dead_hits)
	print("fails: ", fails)
	quit(fails)
