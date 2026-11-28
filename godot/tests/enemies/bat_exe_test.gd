# Headless test: godot --headless --path godot --script res://tests/enemies/bat_exe_test.gd   (docs/enemies/armc02.md checklist 2026-11-02)
# Init ceiling search (triangular, probe 0x823c29c8) on the real stage00_00 grid for every set.dat bat, the hang / wake boxes, the wake box
# mirrored by the facing, the fly ramp / wave / fade, and the death sequence (state 4 plays the sound, state 5 removes it).
extends SceneTree
var fails := 0
var sounds: Array = []

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _bat(pos: Vector2, facing: int, target: Node2D, hit: StageHit = null) -> EnemyBat:
	var b := EnemyBat.new()
	b.position = pos
	b.facing = facing
	b.hit = hit
	b.on_sound = func(id: int, _p: Vector2) -> void: sounds.append(id)
	root.add_child(b)
	b.setup("res://assets/enemies/armc02", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/armc02/enemy.json")), target)
	return b

func _init() -> void:
	var target := Node2D.new()
	target.position = Vector2(5000, 5000)
	root.add_child(target)
	# 1. Init: every stage00_00 bat finds a ceiling; the triangular search 0, 1, 3, 6, ... moves it up by at most 4950 px, so it must end next to its set.dat point
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var set = JSON.parse_string(FileAccess.get_file_as_string("res://assets/stage00/stage00_00_set.json"))
	var n := 0
	var worst := 0.0
	for en in set.enemies:
		if en.name != "armc02":
			continue
		n += 1
		var b := _bat(Vector2(int(en.x), int(en.y)), 1, target, hit)
		b._ensure_init()
		var dy: float = float(en.y) - b.position.y
		worst = maxf(worst, dy)
		print("  bat ", en.x, ",", en.y, " -> ", b.position, " (", dy, " px up)")
		_check("bat %d,%d found a ceiling within 105 px (moved up %d)" % [en.x, en.y, dy], dy >= 0.0 and dy <= 105.0)
		b.queue_free()
	_check("set.dat has bats", n > 0, str(n))
	# 2. a synthetic ceiling: tiles with type 3 above y = 96; a bat at y = 120 climbs 0, 1, 3, 6, 10, 15, 21 = 21 px (y 99), then 28 (y 92 inside) -> pushed to 96
	var g := StageHit.new()
	g.w = 8
	g.h = 8
	g.data.resize(8 * 8 * 2)
	for ty in 6:
		for tx in 8:
			g.set_type(tx, ty, 3)
	var hb := _bat(Vector2(40, 120), 1, target, g)
	hb._ensure_init()
	_check("synthetic ceiling: hangs on the first free row (y 96)", hb.position.y == 96.0, str(hb.position))
	# 3. hang state: speed re-rolled each frame in 60..119.9; box = 10 x 10 under part 0
	hb.position = Vector2(40, 96)
	for i in 4:
		await physics_frame
	_check("hang: state 1", hb.state == EnemyBat.S_HANG, str(hb.state))
	_check("hang: speed in 60..120", hb.max_speed >= 60.0 and hb.max_speed < 120.0, str(hb.max_speed))
	var bx := hb.boxes()
	_check("hang: one 10 x 10 box at (-5, 5) under the position", bx.size() == 1 and bx[0] == Rect2(hb.position + Vector2(-5, 5), Vector2(10, 10)), str(bx))
	# 4. wake box: facing right ahead = x -32..200; target 201 ahead does not wake, 200 does; behind 33 does not
	var tw := Node2D.new()
	root.add_child(tw)
	var wb := _bat(Vector2(400, 100), 1, tw)
	tw.position = Vector2(601, 150)
	wb._ensure_init()
	_check("wake box facing right: 201 ahead outside", not wb._in_wake_box())
	tw.position = Vector2(600, 260)
	_check("wake box facing right: 200 ahead, 160 below inside", wb._in_wake_box())
	tw.position = Vector2(600, 261)
	_check("wake box: 161 below outside", not wb._in_wake_box())
	tw.position = Vector2(368, 100)
	_check("wake box facing right: 32 behind inside", wb._in_wake_box())
	tw.position = Vector2(367, 100)
	_check("wake box facing right: 33 behind outside", not wb._in_wake_box())
	wb.facing = -1
	tw.position = Vector2(200, 100)
	_check("wake box facing left: 200 ahead (left) inside", wb._in_wake_box())
	tw.position = Vector2(432, 100)
	_check("wake box facing left: 32 behind (right) inside", wb._in_wake_box())
	tw.position = Vector2(433, 100)
	_check("wake box facing left: 33 behind outside", not wb._in_wake_box())
	wb.room_at = func(p: Vector2) -> int: return 0 if p.x < 500.0 else 1
	tw.position = Vector2(300, 100)
	_check("same room: inside", wb._in_wake_box())
	wb.room_at = func(p: Vector2) -> int: return 0 if p.x > 350.0 else 1
	_check("other room: no wake", not wb._in_wake_box())
	# 5. wake -> fly: two anim passes, dir toward the target, amp 0.7..1.29, rate 0.05, drift 0.5; ramp 10 x max px/s^2
	wb.room_at = Callable()
	tw.position = Vector2(300, 100)
	wb.facing = -1
	var f := 0
	while wb.state != EnemyBat.S_FLY and f < 200:
		await physics_frame
		f += 1
	_check("wakes and flies", wb.state == EnemyBat.S_FLY, "after %d frames" % f)
	_check("fly: heads toward the target (left)", wb.dir == -1.0)
	_check("fly: amp 0.70..1.29 (rand(-30,30) b exclusive), rate 0.05, drift 0.5", wb.amp >= 0.699 and wb.amp <= 1.291 and wb.rate == 0.05 and wb.drift == 0.5, str(wb.amp))
	for i in 3:
		await physics_frame
	_check("fly: speed ramps (not yet at max after 3 frames, then capped)", wb.cur_speed > 0.0 and wb.cur_speed <= wb.max_speed, "%f / %f" % [wb.cur_speed, wb.max_speed])
	for i in 20:
		await physics_frame
	_check("fly: capped at max after 0.1 s", is_equal_approx(wb.cur_speed, wb.max_speed))
	_check("fly: faces its velocity (left)", wb.facing == -1)
	_check("fly: hit boxes are the OPD frame boxes (not the 10 x 10 region)", wb.boxes().size() == 1 and wb.boxes()[0].size != Vector2(10, 10))
	# 6. fade only while outside the spawn room, clock stands still when back inside
	var room := [0]
	wb.room_at = func(p: Vector2) -> int: return 0 if p.x < 1.0 else room[0]   # spawn point (0, 0) is always room 0
	wb.spawn_pos = Vector2.ZERO
	await physics_frame
	_check("inside the spawn room: opaque", wb.alpha_b == 255 and wb.fade_t == 0.0)
	room[0] = 1
	for i in 10:
		await physics_frame
	_check("outside: fading, alpha = 255 - 240 t", wb.alpha_b < 255 and wb.alpha_b > 0 and wb.fade_t > 0.0, "%d t=%f" % [wb.alpha_b, wb.fade_t])
	var t0: float = wb.fade_t
	var a0: int = wb.alpha_b
	room[0] = 0
	for i in 5:
		await physics_frame
	_check("back inside: clock and alpha stand still", wb.fade_t == t0 and wb.alpha_b == a0)
	room[0] = 1
	for i in 70:
		await physics_frame
	_check("fully faded: removed", wb.removed and wb.alpha_b == 0, "state %d" % wb.state)
	# 7. death: state 4, sound at the next update, removed the update after
	sounds.clear()
	var db := _bat(Vector2(800, 100), 1, target)
	db._ensure_init()
	db.kill()
	_check("kill: state 4, no sound yet, still there", db.state == EnemyBat.S_DYING and sounds.is_empty() and not db.removed)
	await physics_frame
	_check("update 1: SE 0x9f, state 5", sounds == [0x9f] and db.state == EnemyBat.S_GONE and not db.removed, str(sounds))
	await physics_frame
	_check("update 2: removed + hidden", db.removed and not db.visible)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
