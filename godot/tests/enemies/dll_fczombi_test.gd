# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fczombi_test.gd   (docs/enemies/DLL_FCzombi.md, docs/DLC_ENEMIES.md)
# Walker host protocol on EnemyDllBase + FCzombi: body rect -> probe lists (0x82243b90), gravity through the base resolve, wake box, 1 s rise, walk speed / wall turn /
# zone rect turn, fall state, death flame. Floor / wall cells are made in an open part of 00_00 (as enemy_terrain_test.gd).
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fczombi/fczombi"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: EnemyBase, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _zombie(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFcZombi:
	var z := EnemyDllFcZombi.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCzombi")}, target, hard)
	return z

func _init() -> void:
	# 1. EnemyTerrain.register_rect on the zombie's box (-7, -27, 7, 0) -> rect (-7, -26, 7, 1)
	var t := EnemyTerrain.new()
	t.register_rect(-7, -26, 7, 1)
	_check("rect: one head probe (0, -25)", t.n_heads == 1 and t.heads[0] == Vector2(0, -25), str(t.heads[0]))
	_check("rect: three feet at y 0: (0), (-7), (7)", t.n_feet == 3 and t.feet[0] == Vector2(0, 0) and t.feet[1] == Vector2(-7, 0) and t.feet[2] == Vector2(7, 0), str(t.feet))
	_check("rect: height 27 -> n = 1 -> two wall probes (7, -3) (7, -19)", t.n_walls == 2 and t.walls[0] == Vector2(7, -3) and t.walls[1] == Vector2(7, -19), str(t.walls.slice(0, 2)))
	t.register_rect(-30, -10, 30, 3)   # wide rect: feet clamp at +-25; |b - d| = 13 -> n = 0 -> one wall at y floor((b + d) / 2) = -4
	_check("rect: feet clamp to +-25, n = 0 -> one wall (25, -4)", t.feet[1].x == -25.0 and t.feet[2].x == 25.0 and t.n_walls == 1 and t.walls[0] == Vector2(25, -4), str(t.walls[0]))

	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(190, 216):   # floor row y 640 over x 3040..3455
		hit.set_type(tx, 40, 3)
	for ty in range(30, 40):     # wall column at x 3408 (right) and x 3040 (left)
		hit.set_type(213, ty, 3)
		hit.set_type(190, ty, 3)
	var p := Node2D.new()
	root.add_child(p)
	p.position = Vector2(9000, 9000)

	# 2. first frame: the 100 px ray drop puts it on the floor row (y 640); +8 spawn drop then the resolve pushes it back; stays put, not airborne
	var z := _zombie(hit, Vector2(3250, 620), 1, p)
	_step(z, 3)
	_check("first frames: on the floor row (y 640), not airborne", absf(z.position.y - 640.0) <= 1.0 and not z.airborne and z.drop_done, "y %.2f" % z.position.y)
	_check("hidden and waiting in state 0", z.state == EnemyDllFcZombi.S_WAIT and not z.spr.visible and z.boxes().is_empty())
	_check("gravity is on (Load vt+0x28c(1))", z.terrain.gravity_on and z.terrain.registered and z.terrain.n_feet == 3)

	# 3. wake box: |dx| < 128, |dy| < 64 and the same room
	p.position = Vector2(3250 + 128, 640)
	_step(z, 2)
	_check("dx 128: no wake", z.state == EnemyDllFcZombi.S_WAIT)
	p.position = Vector2(3250 + 127, 640 - 63)
	_step(z, 1)
	_check("dx 127, dy 63: wakes (state 1), turns to the player", z.state == EnemyDllFcZombi.S_RISE and z.dir == 1.0 and z.facing == 1, str(z.state))

	# 4. rise: 1 s, scale y 0..1, no hurt box, blinking; then flags 0x40000009 and the walk
	_step(z, 2)
	_check("rise: contact only (flags 0x40000008), no hurt box", z.flags == 0x40000008 and z.hurt_boxes().is_empty())
	var seen_hidden := false
	var seen_shown := false
	for i in 50:
		_step(z, 1)
		seen_hidden = seen_hidden or not z.spr.visible
		seen_shown = seen_shown or z.spr.visible
	_check("rise: blinks (hidden and shown frames), scale y grows", seen_hidden and seen_shown and z.scale_y > 0.7 and z.scale_y < 1.0, "scale %.3f" % z.scale_y)
	var vis0 := z.spr.visible
	var sc0 := z.scale_y
	z.spr.visible = true
	z.scale_y = 1.0
	var full: Array = z.boxes()
	z.scale_y = 0.5
	var half: Array = z.boxes()
	z.scale_y = sc0
	z.spr.visible = vis0
	_check("box follows the part y scale about the part point (0x823d3700): rise box at scale 0.5 has half the height, same width, top halfway to the object point", not full.is_empty() and not half.is_empty() and absf(half[0].size.y - full[0].size.y * 0.5) < 0.01 and half[0].size.x == full[0].size.x and absf((half[0].position.y - z.position.y) - (full[0].position.y - z.position.y) * 0.5) < 0.01, "%s %s" % [full, half])
	_step(z, 12)
	_check("after 1 s: walk, visible, scale 1, flags 0x40000009", z.state == EnemyDllFcZombi.S_WALK and z.spr.visible and z.scale_y == 1.0 and z.flags == 0x40000009, "state %d" % z.state)
	_check("walk speed 60 px/s toward the player", absf(z.vel.x - 60.0) < 0.5, str(z.vel))
	var x0 := z.position.x
	p.position = Vector2(9000, 640)   # far away: it keeps walking in its direction
	_step(z, 30)
	_check("walks 0.5 s: ~30 px", absf((z.position.x - x0) - 30.0) < 4.0, "dx %.2f" % (z.position.x - x0))
	_check("stays on the floor while walking", absf(z.position.y - 640.0) <= 1.0, "y %.2f" % z.position.y)

	# 5. wall turn: the wall column at x 3408 (right probe at x + 8): turns around
	var turned := false
	for i in 400:
		_step(z, 1)
		if z.dir < 0.0:
			turned = true
			break
	_check("turns at the wall (dir -1, facing -1)", turned and z.facing == -1 and z.position.x < 3408.0 and z.position.x > 3380.0, "x %.1f" % z.position.x)
	_check("then walks left at 60", absf(z.vel.x + 60.0) < 0.5, str(z.vel))

	# 6. Hard walks at 90
	var zh := _zombie(hit, Vector2(3200, 620), -1, p, true)
	p.position = Vector2(3190, 640)
	_step(zh, 4)
	for i in 80:
		_step(zh, 1)
	_check("Hard: walk 90 px/s", zh.state == EnemyDllFcZombi.S_WALK and absf(absf(zh.vel.x) - 90.0) < 0.5, str(zh.vel))

	# 7. zone rect: a zombie with a zone [3100, 3300] turns once x passes the edge (1 s cooldown)
	var zz := _zombie(hit, Vector2(3250, 620), 1, p)
	zz.has_zone = true
	zz.zone_rect = Rect2(3100, 600, 200, 100)
	p.position = Vector2(3260, 640)
	_step(zz, 3)
	var g0 := 0
	while zz.state != EnemyDllFcZombi.S_WALK and g0 < 200:
		_step(zz, 1)
		g0 += 1
	var turned_at := 0.0
	for i in 300:
		_step(zz, 1)
		if zz.dir < 0.0:
			turned_at = zz.position.x
			break
	_check("zone rect: turns when x passes the right edge 3300", turned_at > 3300.0 and turned_at < 3312.0, "x %.1f" % turned_at)

	# 8. fall: walked off a ledge -> state 3 (vx 0, gravity), then walk again when landed with the home room updated
	var hit2 := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(200, 206):   # a short ledge at y 640 and a lower floor at y 720
		hit2.set_type(tx, 40, 3)
	for tx in range(206, 222):
		hit2.set_type(tx, 45, 3)
	var zf := _zombie(hit2, Vector2(3260, 620), 1, p)
	p.position = Vector2(3270, 640)
	_step(zf, 3)
	var fell := false
	var landed := false
	for i in 400:
		_step(zf, 1)
		if zf.state == EnemyDllFcZombi.S_FALL:
			fell = true
		if fell and zf.state == EnemyDllFcZombi.S_WALK:
			landed = true
			break
	_check("walks off the ledge: falls (state 3) and lands on the lower floor (y 720)", fell and landed and absf(zf.position.y - 720.0) <= 2.0, "y %.1f" % zf.position.y)

	# 9. death: a hit kill -> state 4, the flame (part 1) plays, gravity off, then removed
	var zd := _zombie(hit, Vector2(3250, 620), 1, p)
	p.position = Vector2(3260, 640)
	_step(zd, 80)
	zd.receive_hit(9999.0)
	_step(zd, 2)
	_check("death: state 4, part 0 hidden, gravity off, wall probes off", zd.state == EnemyDllFcZombi.S_DYING and not zd.spr.visible and not zd.terrain.gravity_on and not zd.p_wall_r)
	_check("death: the flame (common anim 3, offset (0, -16)) plays on part 1", zd.fx != null and zd.fx.animation == "a003" and zd.fx.is_playing() and zd.fx_off == Vector2(0, -16))
	await create_timer(0.6).timeout   # 16 ticks = 0.27 s of anim time
	_step(zd, 2)
	_check("death flame ends: removed", zd.removed and zd.fx_done)

	# 10. zone respawn: reset() brings it back hidden in state 0, gravity on
	p.position = Vector2(9000, 9000)
	zd.spawn_pos = Vector2(3250, 620)
	zd.reset()
	_step(zd, 3)
	_check("reset: state 0, hidden, alive, gravity on", zd.state == EnemyDllFcZombi.S_WAIT and not zd.spr.visible and zd.hp > 0.0 and zd.terrain.gravity_on and not zd.removed)
	for c in root.get_children():
		if c != p: c.queue_free()
	await process_frame
	await process_frame
	_check("no node left behind", root.get_children().size() == 1, str(root.get_child_count()))
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
