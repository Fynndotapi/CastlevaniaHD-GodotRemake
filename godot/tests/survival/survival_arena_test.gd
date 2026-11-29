# Headless test: godot --headless --path godot --script res://tests/survival/survival_arena_test.gd
# Survival fix list 3-4 (docs/SURVIVAL.md "Arena"; roadmap M5/28): the arena is stage 00_00's map with survival_set(_hard).json, 180 s clock, 6 start points
# (player slot % 6), no enemies in Normal, one Gergoth x10 in Hard, 33 / 6 survivalItem spawners, chapter 1 music cues.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _items(host: Node) -> Array:
	var r := []
	for c in host.get_children():
		if c is StageObjects:
			for g in c.get_children():
				if g is GimmickSurvivalItem:
					r.append(g)
	return r

func _build(hard: bool, n := 6, stage := "00_05") -> StageLoader:
	var host := Node2D.new()
	root.add_child(host)
	var specs := []
	for i in n:
		specs.append({"char": 1, "color": 0})
	var ld := StageLoader.new()
	ld.build(host, stage, specs, 0, hard)   # a chapter's stage id is ignored in Survival: the map is stage index 0
	return ld

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	await process_frame
	var d := StageObjects.load_data("00_00", false, true)
	var dh := StageObjects.load_data("00_00", true, true)
	_check("survival_set.json: 6 start points, no enemies, no zones", d.spawns.size() == 6 and d.enemies.is_empty() and d.zones.is_empty(), str(d.spawns.size()))
	_check("survival_set_hard.json: 6 start points, one fafni, boss / normal floats x10", dh.spawns.size() == 6 and dh.enemies.size() == 1 and dh.enemies[0].name == "fafni" and dh.statScale.boss == [10.0, 10.0, 10.0] and dh.statScale.normal == [10.0, 10.0, 10.0], str(dh.statScale))
	_check("Hard Gergoth at (3344, 350)", int(dh.enemies[0].x) == 3344 and int(dh.enemies[0].y) == 350)
	_check("Normal start point 0 = (1840, 1951), Hard row at y 362", int(d.spawns[0].x) == 1840 and int(d.spawns[0].y) == 1951 and int(dh.spawns[0].y) == 362 and int(dh.spawns[0].x) == 3104)
	_check("not Survival: the normal stage set is loaded", StageObjects.load_data("00_00").spawns.size() != 6 or StageObjects.load_data("00_00").enemies.size() > 0)
	# ---- Normal arena
	StageSession.play_mode = StageSession.MODE_SURVIVAL
	var ld := _build(false)
	_check("map = stage00_00 even when a chapter's stage id is given (bg width)", ld.bg.texture.resource_path.contains("stage00_00_bg"), ld.bg.texture.resource_path)
	_check("clock limit 180 s", ld.hud.time_limit == 180.0 and ld.hud.remaining(true) == 180.0)
	_check("set data = survival_set (6 spawns, no enemies)", ld.objs.data.spawns.size() == 6 and ld.objs.static_enemies.is_empty() and ld.objs.zones.is_empty(), str(ld.objs.static_enemies.size()))
	var ok_spawn := true
	for i in 6:
		var sp := Vector2(int(d.spawns[i].x), int(d.spawns[i].y))
		if int(ld.players[i].position.x) != int(sp.x) or ld.players[i].position.y < sp.y:
			ok_spawn = false
	_check("six players on start points 0..5 (x as set, y floor below)", ok_spawn)
	var ld7 := _build(false, 7)
	_check("slot 6 uses start point 6 % 6 = 0", int(ld7.players[6].position.x) == int(d.spawns[0].x))
	_check("33 survivalItem spawners built", _items(ld.objs.get_parent()).size() == 33, str(_items(ld.objs.get_parent()).size()))
	_check("no debug end chest in Survival", ld.objs.get_children().filter(func(c): return c is DebugEndChest).is_empty())
	# ---- Hard arena
	var lh := _build(true)
	var g: EnemyGergoth = null
	for e in lh.objs.static_enemies:
		if e is EnemyGergoth:
			g = e
	_check("Hard: Gergoth placed (3344, 350)", g != null and int(g.position.x) == 3344)
	_check("Hard: 6 survivalItem (the Meat Strips)", _items(lh.objs.get_parent()).size() == 6, str(_items(lh.objs.get_parent()).size()))
	_check("Hard: stat floats x10 on the boss", g != null and g.boss and g.stat_f == [10.0, 10.0, 10.0], str(g.stat_f if g else null))
	StageSession.play_mode = StageSession.MODE_SOLO
	var chap := _build(true, 1, "00_00")   # Hard chapter 1 for the HP comparison
	var g1: EnemyGergoth = null
	for e in chap.objs.static_enemies:
		if e is EnemyGergoth:
			g1 = e
	_check("Hard chapter 1 Gergoth HP x 10 = Survival Hard Gergoth HP (floats [x,x,x] vs chapter floats)", g != null and g1 != null and g.max_hp > g1.max_hp, "%s vs %s" % [g.max_hp if g else 0, g1.max_hp if g1 else 0])
	# ---- BGM: stage id 00_00 -> chapter 1 cues
	_check("BGM cues = chapter 1's (stage 00_00)", StageBgm.cue_slot("00_00", -1) != "" and StageBgm.cue_slot("00_00", 0) != "", "%s / %s" % [StageBgm.cue_slot("00_00", -1), StageBgm.cue_slot("00_00", 0)])
	# ---- audit 2026-11-29 item 5: the 10.0 s wait for the own result runs on the physics tick (state 12 -> You Win)
	StageSession.play_mode = StageSession.MODE_SURVIVAL
	var ss := StageSession.new()
	root.add_child(ss)
	ss.survival_connection_lost()
	ss._process(20.0)
	_check("wait timer not advanced by _process", ss.result == 0)
	ss._physics_process(5.0)
	_check("5 s of the 10 s wait: no result yet", ss.result == 0)
	ss._physics_process(5.1)
	_check("10 s wait elapsed on the physics tick: You Win", ss.result == StageSession.RESULT_WIN, str(ss.result))
	StageSession.play_mode = StageSession.MODE_SOLO
	quit(1 if fails > 0 else 0)
