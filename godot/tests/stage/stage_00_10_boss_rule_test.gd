# Headless test: godot --headless --path godot --script res://tests/stage/stage_00_10_boss_rule_test.gd
# docs/stages/00_10.md fix 2 + fix 3: the stage ends with the stage-record boss only (the first spawned boss-flagged object, 0x825950b0 / +0x28c), here DLL_FcDracula;
# DLL_FcDraPet (spawn 1, ctor 0x88c113f0 +0x3d = 1) is boss-flagged too (statScale boss row, boss cue hook) but does not end the stage. Its +0x3e (a player in its room) starts the boss cue.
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
	ld.build(host, "00_10", [{"char": 1, "color": 0}], 0)
	await physics_frame
	var so: StageObjects = ld.objs
	var p: Player = ld.players[0]
	var dra: EnemyDllFcDracula = null
	var pet: EnemyDllFcDraPet = null
	for b in so.bosses:
		if b is EnemyDllFcDracula: dra = b
		if b is EnemyDllFcDraPet: pet = b
	_check("both are boss-flagged", dra != null and pet != null and dra.boss and pet.boss, str(so.bosses.size()))
	_check("the stage boss (focus enemy) is the first spawn: FcDracula", so.focus_enemy == dra)
	_check("the boss statScale row applies to FcDraPet too", pet.stat_f == so.boss_stat_floats())
	var c: GimmickChest = so.boss_chest
	_check("a real boss chest, dormant", c != null and c.type == GimmickChest.BOSS and c.dormant)
	# FcDraPet finished / removed first: nothing happens
	pet.removed = true
	so._physics_process(1.0 / 60.0)
	_check("FcDraPet gone alone does not wake the chest or set the boss-finished flag", c.dormant and not so.boss_flag)
	pet.removed = false
	# Dracula finished while FcDraPet stays
	dra.removed = true
	so._physics_process(1.0 / 60.0)
	_check("FcDracula finished wakes the chest while FcDraPet stays", pet.removed == false and c.state == GimmickChest.S_FADE and c.visible, str(c.state))
	_check("the boss-finished flag 0x80 is raised (boss doors forced open)", so.boss_flag)
	# the FcDraPet room starts the boss cue (DLL boss music hook)
	var bgm := BgmPlayer.create("00_10")
	root.add_child(bgm)
	bgm.play_stage()
	bgm.watch(so.all_enemies())
	_check("stage cue first", bgm.slot == -1 and bgm.cue_name == "BGM_DLC01_10", bgm.cue_name)
	p.position = pet.position
	p.fx = pet.position.x
	p.fy = pet.position.y
	for i in 10:
		await physics_frame
	_check("a player in FcDraPet's room: boss cue BGM_DLC01_11", bgm.slot == 0 and bgm.cue_name == "BGM_DLC01_11", bgm.cue_name)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
