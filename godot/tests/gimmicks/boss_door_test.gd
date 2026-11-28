# Headless: godot --headless --path godot -s res://tests/gimmicks/boss_door_test.gd
# footSwitch -> bossDoor link (docs/STAGES.md "Boss door and footSwitch"), stage00_00: switch 105 -> door 106 (hold 0.8 s), switch 107 -> door 108 (hold 7 s).
extends SceneTree
var fails := 0
func check(c: bool, msg: String) -> void:
	print(("ok   " if c else "FAIL ") + msg)
	if not c:
		fails += 1
func run(so: StageObjects, secs: float) -> void:
	for i in int(secs * 60.0):
		so._physics_process(1.0 / 60.0)
func solid_col(so: StageObjects, d) -> int:
	var n := 0
	for i in 4:
		var y: int = d.ty0 + 16 * i if d.ceil else d.ty0 - 16 * (i + 1)
		if so.hit.type_at(d.tx, y >> 4) == 3:
			n += 1
	return n
func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var so := StageObjects.new()
	so.setup(hit, "00_00", [])
	root.add_child(so)
	check(so.boss_doors.size() == 2 and so.foot_switches.size() == 2, "2 doors, 2 footSwitches placed")
	var d1 = so.nodes_by_index[106]
	var d2 = so.nodes_by_index[108]
	var s1: FootSwitch = so.nodes_by_index[105]
	var s2: FootSwitch = so.nodes_by_index[107]
	check(d1.closed() and solid_col(so, d1) == 4, "door 106 starts closed, 4 solid tiles")
	run(so, 1.0)
	check(d1.fc == 1.0 and d2.fc == 1.0, "doors stay closed with nobody on the switches")
	s1.contact = true
	run(so, 0.05)
	check(d1.fc == 1.0, "press delay 0.1 s: door still closed at 0.05 s")
	run(so, 0.2)
	check(d1.state == 2 and d1.fc < 1.0, "door 106 opening after the press")
	check(SePlayer.played.has("SE_GM_SWITCH_PUSH"), "footSwitch contact plays 0xe8 (SE_GM_SWITCH_PUSH)")
	check(d2.fc == 1.0, "door 108 unaffected")
	run(so, 0.6)
	check(d1.fc == 0.0 and solid_col(so, d1) == 0, "door 106 fully open (fc 0, no solid tiles)")
	run(so, 5.0)
	check(d1.fc == 0.0, "door 106 stays open while pressed (p1 == 0, switch not latched)")
	s1.contact = false
	run(so, 0.05)
	check(d1.fc == 0.0, "still open right after stepping off")
	run(so, 1.2)   # 0.1 s release delay + 0.8 s hold, then closing starts
	check(d1.fc > 0.0, "door 106 closing after 0.1 + 0.8 s")
	run(so, 1.0)
	check(d1.fc == 1.0 and solid_col(so, d1) == 4, "door 106 closed again")
	check(SePlayer.played.has("SE_GM_ROOM_MOVE"), "door 106 hold end plays 0xf2")
	check(SePlayer.played.has("SE_GM_DOOR_STONE_CLOSE"), "door 106 fully closed plays 0xeb")
	s2.contact = true
	run(so, 1.0)
	check(d2.fc == 0.0, "door 108 open")
	s2.contact = false
	run(so, 6.5)
	check(d2.fc == 0.0, "door 108 holds 7 s after release")
	run(so, 2.0)
	check(d2.fc == 1.0, "door 108 closed after the 7 s hold")
	# 00_07 footSwitch 113 (1792, 640) lies inside a 2-row floor: it stands on the walking surface (y 624), a player standing there presses it
	var hit7 := StageHit.load_bin("res://assets/stage00_07/stage00_07_hit.bin")
	var so7 := StageObjects.new()
	so7.setup(hit7, "00_07", [])
	root.add_child(so7)
	var sw: FootSwitch = so7.nodes_by_index[113]
	check(is_equal_approx(sw.position.y, 624.0), "00_07 switch 113 on the floor surface (y %s)" % sw.position.y)
	var pl := {"fx": 1792.0, "fy": 624.0, "on_ground": true, "dead": false}
	check(sw.is_contact([pl]), "a player standing on it presses it")
	check(d1.z_index == DrawOrder.layer_depth(3, 20196.608) and d1.z_index > DrawOrder.PLAYER and d1.z_index < DrawOrder.SHOT, "door z: layer 3 depth 20196.608 = in front of the players, below enemy bone shots")
	print("FAILS: %d" % fails)
	quit(fails)
