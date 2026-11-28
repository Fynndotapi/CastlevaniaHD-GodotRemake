# Headless test: godot --headless --path godot --script res://tests/stage/hard_mode_test.gd   (docs/HARD_MODE.md)
# Hard loads the _set_hard.dat data (own enemies / objects / floats), normal enemies get floats [0..2], bosses [3..5], and rec+12 is raised to >= 15 in Hard.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _count(d: Dictionary, n: String) -> int:
	var c := 0
	for e in d.get("enemies", []):
		if e.name == n: c += 1
	return c

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	var n01 := StageObjects.load_data("00_01")
	var h01 := StageObjects.load_data("00_01", true)
	_check("00_01 Hard file is another set (sedm 0 -> 2)", _count(n01, "sedm") == 0 and _count(h01, "sedm") == 2, "%d / %d" % [_count(n01, "sedm"), _count(h01, "sedm")])
	_check("00_01 floats Normal 1.25 1.25 1 / Hard 4 4 1", n01.statScale.normal == [1.25, 1.25, 1.0] and h01.statScale.normal == [4.0, 4.0, 1.0], str(h01.statScale))
	_check("00_01 boss floats Hard 2.5 3 2", h01.statScale.boss == [2.5, 3.0, 2.0])
	_check("00_00 Hard file exists (troop 4)", _count(StageObjects.load_data("00_00", true), "troop") == 4)
	var so := StageObjects.new()
	so.data = h01
	so.hard = true
	_check("normal_stat_floats reads the Hard file", so.normal_stat_floats() == [4.0, 4.0, 1.0], str(so.normal_stat_floats()))
	so.data = n01
	so.hard = false
	_check("normal_stat_floats Normal 1.25", so.normal_stat_floats() == [1.25, 1.25, 1.0] and so.boss_stat_floats() == [1.0, 1.0, 1.0])
	var a := CvDamage.enemy_stats(100, 10, 5, false, 1, [1.0, 1.0, 1.0], false)
	var b := CvDamage.enemy_stats(100, 10, 5, false, 1, [4.0, 4.0, 1.0], true)
	_check("Hard: rec ATK 10 raised to 15 then x4 = 60, HP x4", a.atk == 10.0 and b.atk == 60.0 and b.max_hp == 400.0 and b.def == 5.0, str(b))
	var c := CvDamage.enemy_stats(100, 30, 5, false, 1, [1.0, 1.0, 1.0], true)
	_check("Hard: rec ATK 30 kept", c.atk == 30.0)
	# built through StageObjects: Hard 00_01 holds sedm (Normal does not) and every enemy carries the Hard floats
	StageObjects.EMPTY_STAGES = []
	var hit := StageHit.load_bin("res://assets/stage00_01/stage00_01_hit.bin")
	for hard in [false, true]:
		var p := Player.new()
		p.hit = hit
		root.add_child(p)
		p.set_physics_process(false)
		p.set_process(false)
		p.set_process_input(false)
		var s2 := StageObjects.new()
		root.add_child(s2)
		s2.setup(hit, "00_01", [p], hard)
		var sedm := 0
		var floats_ok := true
		var want := [4.0, 4.0, 1.0] if hard else [1.25, 1.25, 1.0]
		for e in s2.static_enemies:
			if e is EnemySeaDemon: sedm += 1
			if not e.boss and e.stat_f != want: floats_ok = false
		_check("00_01 %s: sedm built %d, non-boss floats %s" % ["Hard" if hard else "Normal", sedm, want], (sedm > 0) == hard and floats_ok and s2.static_enemies.size() > 0)
	quit(1 if fails > 0 else 0)
