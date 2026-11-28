# Headless test: godot --headless --path godot --script res://tests/enemies/skeleton_gunman_spawn_test.gd   (docs/enemies/fu_sg.md step 2)
# The real stage 00_07 set.dat: 3 fu_sg entries (param 0) make 9 gunmen (two mates each, params 1 / 2, 48 / 24 px behind); each stands on the floor after the
# first-frame drop (BodyProbe.exe_drop, probe 1 px above the feet), faces its set.dat flip, and starts in its watch state.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _gap(hit: StageHit, x: int, y: int) -> int:
	for d in 400:
		if (hit.type_at(x >> 4, (y + d) >> 4) & 3) != 0:
			return d
	return -1

func _init() -> void:
	SePlayer.enabled = false
	StageObjects.EMPTY_STAGES = []   # 00_07 is still a map-only stage in the game; its set.dat is only spawned here
	var hit := StageHit.load_bin("res://assets/stage00_07/stage00_07_hit.bin")
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	p.set_process(false)
	p.set_process_input(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_07", [p])
	for i in 3:
		await physics_frame
	var gs := so.static_enemies.filter(func(e): return e is EnemySkeletonGunman)
	_check("9 gunmen in 00_07 (3 squads of 3)", gs.size() == 9, str(gs.size()))
	var by_param := [0, 0, 0]
	for g in gs:
		by_param[g.param] += 1
		var gap := _gap(hit, int(g.position.x), int(g.position.y) - 1)
		_check("param %d at (%d, %d) stands on the floor" % [g.param, g.position.x, g.position.y], gap >= 0 and gap <= 1, "gap %d" % gap)
		_check("watch state %d, set.dat facing kept" % (3 + g.param), g.state == 3 + g.param and g.facing == g.home_facing, "state %d facing %d home %d" % [g.state, g.facing, g.home_facing])
	_check("3 of each param", by_param == [3, 3, 3], str(by_param))
	var lead := gs.filter(func(g): return g.param == 0 and int(g.spawn_pos.x) == 1600)
	var m1 := gs.filter(func(g): return g.param == 1 and int(g.spawn_pos.x) == 1552)
	var m2 := gs.filter(func(g): return g.param == 2 and int(g.spawn_pos.x) == 1576)
	_check("squad at x 1600 (faces right): mates at 1552 / 1576", lead.size() == 1 and m1.size() == 1 and m2.size() == 1)
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
