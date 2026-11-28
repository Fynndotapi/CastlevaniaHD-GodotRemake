# Headless test: godot --headless --path godot --script res://tests/enemies/dll_psfishh_test.gd   (docs/enemies/DLL_PSfishh.md)
# DLL_PSfishh (fish man) on EnemyDllBase; values from the DLL (0x8869xxxx).
extends SceneTree
const DIR := "res://assets/enemies_dlc/04/dll_psfishh/fmhb"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _flat() -> StageHit:   # one room (id 1), 200 x 60 tiles, solid floor row 40 (y 640)
	var h := StageHit.new()
	h.w = 200
	h.h = 60
	h.data.resize(200 * 60 * 2)
	for y in 60:
		for x in 200:
			h.data[(y * 200 + x) * 2] = 1
	for x in 200:
		h.set_type(x, 40, 3)
	return h

func _make(hit: StageHit, pos: Vector2, facing: int, target: Node2D, param := 0, hard := false) -> EnemyDllPSfishh:
	var z := EnemyDllPSfishh.new()
	z.position = pos
	z.facing = facing
	z.param = param
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_PSfishh")}, target, hard)
	return z

func _until(e: EnemyDllPSfishh, cond: Callable, max_n := 900) -> int:
	var n := 0
	while not cond.call() and n < max_n:
		await physics_frame
		_step(e, 1)
		n += 1
	return n

func _init() -> void:
	SePlayer.enabled = false
	var hit := _flat()
	var p := Node2D.new()
	root.add_child(p)
	p.position = Vector2(9000, 9000)
	_check("stats row from the DLC EnemyParam", StageObjects._dlc_stats("DLL_PSfishh") != null)
	# 1. spawn: idle anim 0, faces the set.dat facing, base piece only for a param != 0
	var z := _make(hit, Vector2(1600, 640), 1, p)
	_step(z, 3)
	_check("wait state, anim 0, dir +1, no base piece", z.state == EnemyDllPSfishh.S_WAIT and z.spr.animation == "a000" and z.dir == 1.0 and not z.base_b.visible, "%d %s" % [z.state, z.spr.animation])
	_check("hurt box present", not z.hurt_boxes().is_empty())
	_check("snap list = box 0 of frame 0 as is (44, 13, 30, 25) about the pivot (67, 24), mirrored with the flip 2 (x -7 .. 23): head (8, -10), feet y 13; gravity on again after the first pre-think (Load lowered it)", z.terrain.registered and z.terrain.gravity_on and z.terrain.heads[0] == Vector2(8, -10) and z.terrain.feet[0] == Vector2(8, 13), "%s %s" % [z.terrain.heads[0], z.terrain.feet[0]])
	var zb := _make(hit, Vector2(1600, 640), -1, p, 1)
	_step(zb, 2)
	_check("param 1: base frame shown, dir -1", zb.base_b.visible and zb.dir == -1.0)
	_check("draw: the param base piece (B0) is in the effect band (record default depth 25000), the body in the enemy band, the death pieces in ascending depth (tree) order", zb.base_b.z_index == DrawOrder.EFFECT_ORTHO and not zb.base_b.z_as_relative and zb.z_index == DrawOrder.layer_depth(3, 10000.0) and zb.pieces[0].get_index() < zb.pieces[1].get_index() and zb.pieces[1].get_index() < zb.pieces[2].get_index())
	# 2. detect 128 x 80, same room only
	p.position = Vector2(1600 + 140, 640)
	_step(z, 30)
	_check("target outside 128 px: stays", z.state == EnemyDllPSfishh.S_WAIT)
	p.position = Vector2(1600 + 100, 640 - 40)
	_step(z, 3)
	_check("target inside: attack state, facing already right (no turn anim)", z.state == EnemyDllPSfishh.S_ATTACK and z.spr.animation == "a000" and z.wait >= 1.5 and z.wait <= 2.5, "%d %f" % [z.state, z.wait])
	# 3. attack: wait, anim 1 (breath), shot at anim time 133 ticks, anim 2, back to wait
	var n: int = await _until(z, func(): return z.shots_requested > 0)
	_check("shot after the wait and 133 ticks of anim 1", z.shots_requested == 1 and z.spr.animation == "a002" and n * 2 > int((z.wait + 133.0 / 60.0) * 60.0) - 8, "n %d wait %f" % [n, z.wait])
	_check("shot record: flags 0x4000010a, power 1.2 x, (x + 24, y + 2)", z.shot_log[0].flags == 0x4000010a and z.shot_log[0].power == 1.2 and z.shot_log[0].pos == z.position + Vector2(24, 2))
	_check("shot object built: DllShotPsFishh, v (150, 0), power 1.2 x atk, breakable", z.shots.size() == 1 and z.shots[0] is DllShotPsFishh and z.shots[0].vel == Vector2(150, 0) and absf(z.shots[0].atk - z.atk * 1.2) < 0.001 and (z.shots[0].flags & 8) != 0)
	n = await _until(z, func(): return z.state == EnemyDllPSfishh.S_WAIT)
	_check("anim 2 played out, back to wait", z.state == EnemyDllPSfishh.S_WAIT and z.spr.animation == "a000", "%d %s" % [z.state, z.spr.animation])
	# 4. turn: the target behind -> anim 3 (turn), dir flips at its end
	p.position = Vector2(9000, 9000)
	var t := _make(hit, Vector2(1600, 640), 1, p)
	_step(t, 2)
	p.position = Vector2(1600 - 80, 640)
	_step(t, 2)
	_check("target behind: turn anim 3", t.state == EnemyDllPSfishh.S_ATTACK and t.spr.animation == "a003" and t.dir == 1.0, "%s st %d dir %f" % [t.spr.animation, t.state, t.dir])
	n = await _until(t, func(): return t.dir == -1.0)
	_check("dir flips at the end of the turn, idle anim", t.dir == -1.0 and t.spr.animation == "a000", "n %d" % n)
	# 5. hit wakes it without the detect box; Hard wait 1.0..1.5
	var h2 := _make(hit, Vector2(1600, 640), 1, p, 0, true)
	p.position = Vector2(9000, 9000)
	_step(h2, 2)
	h2.hit_flag = true
	_step(h2, 2)
	_check("hit: attack state, Hard wait 1.0..1.5", h2.state == EnemyDllPSfishh.S_ATTACK and h2.wait >= 1.0 and h2.wait <= 1.5, "%d %f" % [h2.state, h2.wait])
	# 6. stacking: another fish at (x, row + 14) -> gravity off, y snapped to the row (24 px grid from the home y)
	var a := _make(hit, Vector2(1000, 640), 1, p)
	var b := _make(hit, Vector2(1000, 640 + 14 - 2), 1, p)
	a.find_enemy = func(_n: String, pt: Vector2, me: Node) -> Node2D: return b if (me == a and pt.distance_to(b.position) < 30.0) else null
	_step(a, 3)
	_check("another fish at the point: gravity off", not a.terrain.gravity_on)
	# 7. death: parts: A0 hidden, three pieces shown, pieces 2 / 3 sink 3 px, 0.2 s, then puffs and a 0.8 s fade, removed, effects free
	var d := _make(hit, Vector2(1600, 640), 1, p)
	var fx0 := root.get_children().filter(func(q): return q is FxSprite).size()
	_step(d, 3)
	d.kill()
	_step(d, 3)
	_check("death: body hidden, 3 pieces shown, no hurt box", d.state == EnemyDllPSfishh.S_DYING and not d.spr.visible and d.pieces[0].visible and d.pieces[2].visible and d.hurt_boxes().is_empty())
	_step(d, 25)
	_check("pieces sink 3 px", d.piece_sink == 3.0, str(d.piece_sink))
	_step(d, 30)
	var fx1 := root.get_children().filter(func(q): return q is FxSprite).size()
	_check("puffs while fading", d.puffs >= 1 and fx1 - fx0 >= 1, "%d %d" % [d.puffs, fx1 - fx0])
	_step(d, 70)
	_check("removed after the 0.8 s fade", d.removed and not d.pieces[0].visible, str(d.state))
	for q in root.get_children():   # the other fish keep shooting during the wait (their shots burst on the floor): remove every source first
		if q is EnemyBase or q is DllShotPsFishh:
			q.queue_free()
	for i in 400:
		await physics_frame
	var left := root.get_children().filter(func(q): return q is FxSprite).size()
	_check("effects free themselves", left == 0, str(left))
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
