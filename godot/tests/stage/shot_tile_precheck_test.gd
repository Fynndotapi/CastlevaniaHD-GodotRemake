# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/stage/shot_tile_precheck_test.gd
# SO-P6-2: tile-contact pre-check 0x82482ac0 (ShotTilePrecheck, forward trace over room ids / overlay / empty cells) and the Skeleton bone hook.
extends SceneTree
var fails := 0
func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _grid() -> StageHit:
	var sh := StageHit.new()
	sh.w = 200; sh.h = 10
	sh.data = PackedByteArray()
	sh.data.resize(sh.w * sh.h * 2)
	return sh

func _cell(sh: StageHit, x: int, room: int, type: int) -> void:
	for y in sh.h:
		sh.data[(y * sh.w + x) * 2] = room
		sh.data[(y * sh.w + x) * 2 + 1] = type

func _init() -> void:
	var at := Vector2(5 * 16 + 8, 40)   # a shot at the first wall cell (x = 5), moving right
	var v := Vector2(100, 0)
	# room 5 wall of 2 cells (x 5, 6), then room-5 air (x 7..): the contact is dropped (the shot passes)
	var a := _grid()
	for x in range(0, 100):
		_cell(a, x, 5, 0)
	_cell(a, 5, 5, 3)
	_cell(a, 6, 5, 3)
	_check("2-cell room-5 wall then room-5 air: passes (contact dropped)", not ShotTilePrecheck.passes(a, at, v, 5))
	# the same wall followed by a room-0 cell: stops at the first room-0 step (trace point x = 5*16+8+16k)
	_cell(a, 7, 5, 3)
	_cell(a, 8, 0, 3)
	_check("wall then a room-0 cell: the contact counts", ShotTilePrecheck.passes(a, at, v, 5))
	# overlay byte stops it
	var b := _grid()
	for x in range(0, 100):
		_cell(b, x, 5, 0)
	_cell(b, 5, 5, 3)
	_cell(b, 6, 5, 3)
	b.set_type(7, 2, 3)
	var at2 := Vector2(5 * 16 + 8, 2 * 16 + 8)
	_check("overlay byte ahead: the contact counts", ShotTilePrecheck.passes(b, at2, v, 5))
	# a 1024+ px solid run of own-room cells: dropped
	var c := _grid()
	for x in range(0, 200):
		_cell(c, x, 5, 3)
	_check("past 1024 px of wall: dropped", not ShotTilePrecheck.passes(c, Vector2(8, 40), v, 5))
	# zero velocity: dropped (no direction)
	_check("zero velocity: dropped", not ShotTilePrecheck.passes(c, Vector2(8, 40), Vector2.ZERO, 5))
	# Skeleton bone hook: thrown at an interior room wall it flies through
	var d := _grid()
	for x in range(0, 100):
		_cell(d, x, 5, 0)
	_cell(d, 5, 5, 3)
	var world := Node2D.new()
	root.add_child(world)
	var bone := SomaSoulShot.new()
	bone.setup_soul(1, 1, 10.0)
	bone.vel = Vector2(100, 0)
	bone.position = Vector2(64, 40)
	bone.is_solid = d.point
	bone.pre_hit = d
	world.add_child(bone)
	for i in 60:
		bone.vel.y = 0.0
		bone._physics_process(1.0 / 60.0)
	_check("Skeleton bone at an interior room wall flies through (no bounce)", bone.position.x > 100.0 and bone.vel.x > 0.0, str(bone.position))
	var bone2 := SomaSoulShot.new()
	bone2.setup_soul(1, 1, 10.0)
	bone2.vel = Vector2(100, 0)
	bone2.position = Vector2(64, 40)
	bone2.is_solid = d.point
	world.add_child(bone2)
	for i in 60:
		bone2.vel.y = 0.0
		bone2._physics_process(1.0 / 60.0)
	_check("without the pre-check the same wall bounces the bone", bone2.vel.x < 0.0 or bone2.position.x < 90.0, str(bone2.position))
	# Skeleton Gunman (contact point = position - 10 unit(v)), Merman soul water, Malachi (Nightmare): the same wall of room 5 followed by room-5 air is flown through
	var g := SomaSoulGunman.new()
	g.setup_soul(1, 1, 10.0)
	g.place(Vector2(0, 56))   # (23, 40)
	g.pre_hit = d
	g.stage_hit = d
	world.add_child(g)
	for i in 30:
		g.step(1.0 / 60.0)
	_check("Skeleton Gunman bullet flies through an interior room wall", not g.dead and g.position.x > 100.0, str(g.position))
	var g2 := SomaSoulGunman.new()
	g2.setup_soul(1, 1, 10.0)
	g2.place(Vector2(0, 56))
	g2.stage_hit = d
	world.add_child(g2)
	for i in 30:
		g2.step(1.0 / 60.0)
	_check("without the pre-check the Gunman bullet ends on that wall", g2.dead and g2.position.x < 100.0, str(g2.position))
	var w := SomaSoulMerman.SoulWater.new()
	w.stage_hit = d
	world.add_child(w)
	w.launch(Vector2(40, 40), 1, 10.0, RandomNumberGenerator.new())
	for i in 60:
		w.step(1.0 / 60.0)
	_check("Merman soul water flies through an interior room wall", not w.dead and w.position.x > 100.0, str(w.position))
	var nm := CharlotteNightmare.make(1, 10.0, Vector2(0, 40))
	nm.is_solid = d.point
	nm.pre_hit = d
	nm.spr = Sprite2D.new()
	world.add_child(nm)
	for i in 150:
		nm.step(1.0 / 60.0)
	_check("Malachi (Nightmare) flies through an interior room wall", nm.state != 2 and nm.position.x > 100.0, str(nm.position) + " state " + str(nm.state))
	var nm2 := CharlotteNightmare.make(1, 10.0, Vector2(0, 40))
	nm2.is_solid = d.point
	nm2.spr = Sprite2D.new()
	world.add_child(nm2)
	for i in 150:
		nm2.step(1.0 / 60.0)
	_check("without the pre-check Malachi stops on that wall", nm2.state == 2 or nm2.position.x < 100.0, str(nm2.position))
	print("RESULT ", "OK" if fails == 0 else "FAILED (%d)" % fails)
	quit(1 if fails else 0)
