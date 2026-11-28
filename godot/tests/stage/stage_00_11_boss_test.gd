# Headless test: godot --headless --path godot --script res://tests/stage/stage_00_11_boss_test.gd
# docs/stages/00_11.md fix 2 + fix 3: DLL_Ryukotsu (spawn 0, ctor 0x8bf113f0 +0x3d = 1) is the stage boss of 00_11 (no stand-in): boss-flagged, the intro focus, its +0x3e (target in its
# room) starts BGM_DLC04_02, its +0x3f stops the music, its +0x41 (finished, host +0x1d3) wakes the boss chest; the three other Fuma bosses (FuDokugan / FuKyokotsu / FuRyukibi) are ordinary placements.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	await process_frame
	var host := Node2D.new()
	root.add_child(host)
	seed(7)
	var ld := StageLoader.new()
	ld.build(host, "00_11", [{"char": 1, "color": 0}], 0)
	await physics_frame
	var so: StageObjects = ld.objs
	var p: Player = ld.players[0]
	var ryu: EnemyDllRyukotsu = null
	var mids := 0
	for e in so.static_enemies:
		if e is EnemyDllRyukotsu:
			ryu = e
		elif e.get_meta("set_name", "") in ["DLL_FuDokugan", "DLL_FuKyokotsu", "DLL_FuRyukibi"]:
			mids += 1
			_check("%s is not boss-flagged" % e.get_meta("set_name"), not e.boss)
	_check("the three other Fuma bosses placed", mids == 3, str(mids))
	_check("Ryukotsu is boss-flagged, the stage boss and the intro focus", ryu != null and ryu.boss and so.boss == ryu and so.focus_enemy == ryu and so.bosses == [ryu])
	_check("the real boss chest is not the room-entry stand-in", not so.boss_skipped)
	var c: GimmickChest = so.boss_chest
	_check("a real boss chest, dormant", c != null and c.type == GimmickChest.BOSS and c.dormant)
	for i in 120:
		await physics_frame
	_check("dormant while Ryukotsu lives (a player in another room)", c.dormant and not so.boss_flag)
	var bgm := BgmPlayer.create("00_11")
	root.add_child(bgm)
	bgm.play_stage()
	bgm.watch(so.all_enemies())
	_check("stage cue first", bgm.slot == -1 and bgm.cue_name == "BGM_DLC04_01", bgm.cue_name)
	p.position = ryu.position
	p.fx = ryu.position.x
	p.fy = ryu.position.y
	for i in 30:
		await physics_frame
	_check("a player in his room: Ryukotsu's +0x3e starts BGM_DLC04_02", ryu.flag_3e and bgm.slot == 0 and bgm.cue_name == "BGM_DLC04_02", bgm.cue_name)
	ryu.state = 10
	ryu.sub = 5
	ryu.receive_hit(ryu.max_hp * 5.0, 0)
	for i in 10:
		await physics_frame
	_check("state 11: +0x3f raised, the music stops, the chest still sleeps", ryu.state == 11 and ryu.flag_3f and bgm.slot == -2 and c.dormant, "%d %s %d" % [ryu.state, ryu.flag_3f, bgm.slot])
	for i in 600:
		await physics_frame
	_check("+0x41: finished, the chest wakes", ryu.flag_41 and ryu.finished and not c.dormant, "%s %s" % [ryu.finished, c.state])
	_check("the boss-finished flag 0x80 is raised", so.boss_flag)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
