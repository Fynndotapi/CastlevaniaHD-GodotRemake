# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/tile_precheck_owners_test.gd
# DLC_ENEMIES.md "Sonnet fix list PC-O": the tile pre-check (ShotTilePrecheck) in its owners: PC-O1 Holy Lightning bolt, PC-O2 Summon Skeleton bone,
# PC-O3 Minotaur rock, PC-O4 Amalaric Sniper arrow (enemy and Soma's soul). Row 10 (y 160..175) is room 5; cell 10 is a wall; behind it
# either air of room 5 (the shot passes) or walls of room 0 (the contact counts).
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _grid(behind_wall: bool, wall_type := 3) -> StageHit:
	var sh := StageHit.new()
	sh.w = 60
	sh.h = 40
	sh.data.resize(sh.w * sh.h * 2)
	for x in sh.w:
		sh.data[(10 * sh.w + x) * 2] = 5
	sh.data[(10 * sh.w + 10) * 2 + 1] = wall_type
	if behind_wall:
		for x in range(11, 16):
			sh.data[(10 * sh.w + x) * 2] = 0
			sh.data[(10 * sh.w + x) * 2 + 1] = 3
	return sh

func _bolt(h: StageHit) -> YokoShot:
	var b := YokoShot.new()
	b.setup_spirit(2, 1, 5.0, Vector2(0, 0))
	b.position = Vector2(120, 168)
	b.theta = 0.0
	b.is_solid = h.point
	b.room_of = h.room_px
	b.stage_hit = h
	root.add_child(b)
	await physics_frame
	return b

func _bolt_run(h: StageHit, frames: int) -> YokoShot:
	var b: YokoShot = await _bolt(h)
	for i in frames:
		b._physics_process(DT)
		if b.state == 4:
			break
	return b

func _bone(h: StageHit) -> CharlotteSummonShot:
	var s := CharlotteSummonShot.make_bone(1, 5.0, Vector2(120, 168))
	s.vel = Vector2(200, 0)
	s.is_solid = h.point
	s.room_of = h.room_px
	s.stage_hit = h
	root.add_child(s)
	await physics_frame
	return s

func _initialize() -> void:
	SePlayer.enabled = false
	# PC-O1
	var b1: YokoShot = await _bolt_run(_grid(false), 150)
	_check("PC-O1 bolt into a wall of its own room with air behind flies on", b1.state != 4 and b1.position.x > 176.0, "state %d x %.1f" % [b1.state, b1.position.x])
	var b2: YokoShot = await _bolt_run(_grid(true), 150)
	_check("PC-O1 the same wall with room 0 behind stops the bolt (state 4)", b2.state == 4, "state %d x %.1f" % [b2.state, b2.position.x])
	# PC-O2
	var s1: CharlotteSummonShot = await _bone(_grid(false))
	for i in 30:
		s1.step(DT)
	_check("PC-O2 bone into a one-cell wall of its own room above air passes it", s1.bounces == 0 and s1.position.x > 176.0, "bounces %d x %.1f" % [s1.bounces, s1.position.x])
	var s2: CharlotteSummonShot = await _bone(_grid(true))
	for i in 30:
		s2.step(DT)
	_check("PC-O2 with room 0 behind the wall the bone bounces", s2.bounces >= 1, "bounces %d" % s2.bounces)
	# PC-O3
	var r1 := EnemyMinoShot.new()
	r1.launch(Vector2(120, 168), Vector2(300, -5), 10.0)
	r1.stage_hit = _grid(false)
	root.add_child(r1)
	await physics_frame
	for i in 30:
		r1.step()
	_check("PC-O3 rock sideways into a one-cell wall of its own room passes", r1.bounces == 0, "bounces %d x %.1f" % [r1.bounces, r1.position.x])
	var r2 := EnemyMinoShot.new()
	r2.launch(Vector2(120, 168), Vector2(300, -5), 10.0)
	r2.stage_hit = _grid(true)
	root.add_child(r2)
	await physics_frame
	for i in 30:
		r2.step()
	_check("PC-O3 a wall backed by room 0 bounces the rock", r2.bounces >= 1, "bounces %d" % r2.bounces)
	# PC-O4 enemy arrow
	for case in [[false, 3, false, "type 3 wall, air of the launch room behind: keeps flying"], [true, 3, true, "type 3 wall backed by room 0: knocked away"],
			[true, 2, true, "type 2 wall backed by room 0: knocked away"], [false, 0x43, false, "a slope cell: keeps flying"]]:
		var a := EnemyArrow.new()
		a.dir = Vector2(1, 0)
		a.position = Vector2(120, 168)
		a.stage_hit = _grid(case[0], case[1])
		a.on_sound = func(_i, _p) -> void: pass
		root.add_child(a)
		await physics_frame
		for i in 20:
			a._physics_process(DT)
		var ok: bool = a.knocked == case[2]
		if case[2]:
			ok = ok and a.vel.x == -120.0 and not a.harmful
		_check("PC-O4 enemy arrow " + case[3], ok, "knocked %s vel %s" % [str(a.knocked), str(a.vel)])
	# PC-O4 soul arrow
	for case in [[false, 3, false, "air of the launch room behind: keeps flying"], [true, 3, true, "wall backed by room 0: knocked away"], [false, 0x43, false, "slope cell: keeps flying"]]:
		var sa := SomaSoulSniper.Arrow.new()
		sa.dir = Vector2.RIGHT
		sa.position = Vector2(120, 168)
		sa.stage_hit = _grid(case[0], case[1])
		root.add_child(sa)
		await physics_frame
		for i in 20:
			sa.step(DT)
		var ok: bool = sa.knocked == case[2]
		if case[2]:
			ok = ok and sa.vel.x == -120.0 and not sa.harmful
		_check("PC-O4 soul arrow " + case[3], ok, "knocked %s" % str(sa.knocked))
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
