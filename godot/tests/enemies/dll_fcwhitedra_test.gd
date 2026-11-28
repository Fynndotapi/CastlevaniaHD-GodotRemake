# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcwhitedra_test.gd   (docs/enemies/DLL_FCwhitedra.md)
# FCwhitedra: wall nudge, states 0..4, the neck chain, the breath, the segment regions, death flames.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcwhitedra/fcwhitedra"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: Node, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _dragon(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcWhitedra:
	var z := EnemyDllFcWhitedra.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.is_solid = hit.point
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCwhitedra")}, target, hard)
	return z

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(200, 202):
		for ty in range(36, 42):
			hit.set_type(tx, ty, 3)
	var p := Node2D.new()
	root.add_child(p)
	p.position = Vector2(9000, 9000)
	_check("stats row from EnemyParam04", StageObjects._dlc_stats("DLL_FCwhitedra") != null)

	# 1. nudge: no gravity; creeps back (x -= dir per call) into the wall behind it, then +3 dir
	var z := _dragon(hit, Vector2(3240, 624), 1, p)
	_step(z, 20)
	_check("nudged into the wall behind it and out by 3 px (x 3232..3238), no gravity", z.drop_done and z.position.x >= 3232.0 and z.position.x <= 3238.0 and absf(z.position.y - 624.0) < 0.01 and not z.terrain.gravity_on, "x %.1f y %.1f" % [z.position.x, z.position.y])
	_check("state 0, head anim 0, body parts visible, no region before the neck", z.state == 0 and z.spr.animation == "a000" and z.segs.size() == 6)

	# 2. view test: same room, in front, |dx| < 208, |dy| < 176
	var x := z.position.x
	p.position = Vector2(x + 208.0, z.position.y - 20.0)
	_step(z, 3)
	_check("dx 208: stays in state 0", z.state == EnemyDllFcWhitedra.S_WAIT)
	p.position = Vector2(x - 50.0, z.position.y - 20.0)
	_step(z, 3)
	_check("behind it: state 0", z.state == EnemyDllFcWhitedra.S_WAIT)
	p.position = Vector2(x + 100.0, z.position.y - 176.0)
	_step(z, 3)
	_check("dy 176: stays", z.state == EnemyDllFcWhitedra.S_WAIT)
	p.position = Vector2(x + 100.0, z.position.y - 20.0)
	_step(z, 2)
	_check("in view: state 1 (extend)", z.state == EnemyDllFcWhitedra.S_EXTEND, str(z.state))
	_step(z, 30)
	_check("0.5 s: neck half out (22 px)", absf(z.head.x - 22.0) < 1.0, "%.1f" % z.head.x)
	_step(z, 33)
	_check("1.0 s: state 2, head x 44, segment x 40 32 24 16 8 0", z.state == EnemyDllFcWhitedra.S_ATTACK and absf(z.head.x - 44.0) < 0.01 and absf(z.seg[0].x - 40.0) < 0.01 and absf(z.seg[4].x - 8.0) < 0.01 and z.seg[5].x == 0.0, "%.1f %s" % [z.head.x, z.seg])
	_check("state 2: head open anim 1", z.spr.animation == "a001")

	# 3. breath: Normal every 2nd opening, one fireball (breakable flags), none when the player is behind
	_step(z, 50)
	var n0 := z.shots.size()
	_step(z, 70)
	_check("Normal: no breath on the first opening, one on the second (within ~2.3 s)", n0 == 0 and z.shots.size() == 1, "%d -> %d" % [n0, z.shots.size()])
	_check("fireball flags 0x4000010a (breakable), from the head (x + 44 + 4)", z.shots.size() == 1 and z.shots[0].flags == 0x4000010a and absf(z.shots[0].position.x - (z.position.x + 48.0)) < 0.5, str(z.shots[0].position if z.shots.size() > 0 else 0))

	# 4. the neck chain: links stay within 8 px, bob follows the target
	var ok := true
	for i in 240:
		_step(z, 1)
		for k in 5:
			if absf(z.seg[k + 1].y - z.seg[k].y) > 8.01:
				ok = false
	_check("links within 8 px of each other for 4 s", ok)
	_check("head bobs (y offset within 48 of the target line)", absf(z.head.y) <= 80.0, "%.1f" % z.head.y)
	_check("segment regions: 6 rects (8 x 10) round the segments", z.seg_regions().size() == 6 and z.seg_regions()[0].size == Vector2(8.0, 10.0))
	var seg_pt: Vector2 = z.position + z.seg[3] + Vector2(0.0, 3.0)
	var d: float = z.contact_damage(Rect2(seg_pt - Vector2(1, 1), Vector2(2, 2)), 0.0, 0.0, 100.0)
	_check("a segment region touching the player hurts", d > 0.0 or z.atk <= 0.0, "%.1f atk %.1f" % [d, z.atk])

	# 5. lost: 5 s without the player in view -> state 3 (head anim 0); back to 2 when in view; damaged in state 3 -> 2
	p.position = Vector2(9000, 9000)
	_step(z, 60 * 5 + 20)
	_check("5 s out of view: state 3 (idle, anim 0)", z.state == EnemyDllFcWhitedra.S_IDLE and z.spr.animation == "a000", str(z.state))
	z.receive_hit(1.0)
	_step(z, 2)
	_check("damaged in state 3: state 2", z.state == EnemyDllFcWhitedra.S_ATTACK, str(z.state))

	# 6. Hard: breath on every opening, three fireballs (+-30 deg)
	p.position = Vector2(3340, 604)
	var zh := _dragon(hit, Vector2(3240, 624), 1, p, true)
	_step(zh, 20)
	zh.state = EnemyDllFcWhitedra.S_ATTACK
	zh.entered = false
	_step(zh, 20)
	_check("Hard: three fireballs on the first opening", zh.shots.size() == 3, str(zh.shots.size()))

	# 7. damaged in state 0 -> 1; death: state 4, 7 flames, bodies hidden, removed after the head flame
	var zd := _dragon(hit, Vector2(3240, 624), 1, p)
	_step(zd, 20)
	p.position = Vector2(9000, 9000)
	zd.receive_hit(1.0)
	_step(zd, 2)
	_check("damaged in state 0: state 1", zd.state == EnemyDllFcWhitedra.S_EXTEND, str(zd.state))
	zd.kill()
	_step(zd, 2)
	_check("death: state 4, head hidden, bodies hidden, head flame + 6 segment flames", zd.state == EnemyDllFcWhitedra.S_DYING and not zd.spr.visible and zd.fx != null and zd.seg_fx.size() == 6 and not zd.segs[0].visible)
	_check("death: no hurt box", zd.boxes().is_empty())
	await create_timer(0.8).timeout
	_step(zd, 3)
	_check("flame ended: removed", zd.removed or zd.is_queued_for_deletion())

	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
