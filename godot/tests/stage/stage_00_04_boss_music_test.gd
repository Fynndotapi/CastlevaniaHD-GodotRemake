# Headless test: godot --headless --path godot --script res://tests/stage/stage_00_04_boss_music_test.gd
# docs/stages/00_04.md fix 1: Astarte's intro state (0x822625d0) switches the stage music to the boss cue BGM_2_B1, her death entry (0x82265008) stops it (stop byte
# [0x8291d9d0]+0x24), through main.gd's BgmPlayer.watch like the other bosses.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	await process_frame
	var hit := StageHit.load_bin(StageLoader.stage_dir("00_04") + "_hit.bin")
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_04", [p])
	var a: EnemyAsyu = so.boss as EnemyAsyu
	_check("Astarte is the 00_04 boss", a != null)
	var bgm := BgmPlayer.create("00_04")
	root.add_child(bgm)
	bgm.play_stage()
	bgm.watch(so.all_enemies())
	_check("stage cue BGM_2_2 first", bgm.slot == -1 and bgm.cue_name == "BGM_2_2", bgm.cue_name)
	a._go(EnemyAsyu.S_INTRO)
	a._think(1.0 / 60.0)
	_check("intro first frame switches to the boss cue BGM_2_B1", bgm.slot == 0 and bgm.cue_name == "BGM_2_B1", bgm.cue_name)
	a._think(1.0 / 60.0)
	_check("one switch only (second frame: same cue)", bgm.cue_name == "BGM_2_B1")
	a.hp = 0.0
	a._on_death()
	a._think(1.0 / 60.0)
	_check("death entry stops the music", bgm.slot == -2, str(bgm.slot))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
