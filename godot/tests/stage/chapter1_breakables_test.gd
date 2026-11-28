# Headless test: godot --headless --path godot --script res://tests/stage/chapter1_breakables_test.gd
# footBreakFloor (00_07), eraseWall (00_08), attackSwitch (00_02): docs/gimmicks/{footBreakFloor,eraseWall,attackSwitch}.md
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _stage(id: String) -> StageObjects:
	var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [id.substr(0, 5), id])
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, id, [])
	return so

func _init() -> void:
	StageObjects.EMPTY_STAGES = []   # chapters 3-6 load as empty debug maps (M4); this test needs their real set.dat objects
	var so := _stage("00_07")
	var fl: Array = []
	for n in so.nodes_by_index.values():
		if n is GimmickFootBreakFloor:
			fl.append(n)
	_check("5 footBreakFloor in 00_07", fl.size() == 5, str(fl.size()))
	var f: GimmickFootBreakFloor = fl[0]
	var c := f.rect().get_center()
	_check("solid before", so.hit.solid(int(c.x), int(c.y)))
	f.advance(0.5, 0)
	_check("no contact: no progress", f.tick == 0.0 and not f.broken)
	f.advance(0.5, 1)   # 30 ticks * 0.25 = 7.5 ticks -> step 1
	_check("one contact for 0.5 s = step 1", f.shown == 1 and not f.broken, str(f.tick))
	SePlayer.played.clear()
	f.advance(10.0, 1)
	_check("breaks, SE 0xfe", f.broken and SePlayer.played.has(SePlayer.cue(0xfe)), str(SePlayer.played))
	_check("collision gone", not so.hit.solid(int(c.x), int(c.y)))
	var f2: GimmickFootBreakFloor = fl[1]
	f2.advance(0.1, 9)   # clamped to 4 contacts: speed 1.0 -> 6 ticks = step 1
	_check("contacts clamp at 4", f2.shown == 1, str(f2.tick))

	var so8 := _stage("00_08")
	var ew: GimmickEraseWall = null
	var bw: GimmickBreakWall = null
	for n in so8.nodes_by_index.values():
		if n is GimmickEraseWall: ew = n
		if n is GimmickBreakWall: bw = n
	_check("eraseWall child of the break wall", ew != null and bw != null)
	ew.update(1.0, [])
	_check("waits until 0x209", ew.state == 1 and ew.spr.modulate.a == 1.0)
	bw.toggled.emit(true)
	ew.update(0.0, []); ew.update(1.5, [])
	_check("fading: alpha 0.5 after 1.5 s", ew.state == 2 and absf(ew.spr.modulate.a - 0.5) < 0.001, str(ew.spr.modulate.a))
	ew.update(2.0, [])
	_check("gone after 3 s", ew.state == 3 and not ew.visible)

	var so2 := _stage("00_02")
	var sw: GimmickAttackSwitch = null
	for n in so2.nodes_by_index.values():
		if n is GimmickAttackSwitch: sw = n
	_check("attackSwitch 56 px square centred on x,y", sw != null and sw.hurt_rect() == Rect2(Vector2(2408 - 28, 390 - 28), Vector2(56, 56)), str(sw.hurt_rect() if sw else ""))
	var got := [0]
	sw.triggered.connect(func(): got[0] += 1)
	_check("hit triggers", sw.take_hit(5.0) and got[0] == 1)
	_check("cool-down blocks", not sw.take_hit(5.0))
	sw.update(0.6, [])
	_check("re-arms after 0.5 s", sw.take_hit(5.0) and got[0] == 2)
	# the cool-down is the hitting region's re-hit time (0.5 s only without one); power 0 counts (0x823b8e88 does not test the damage)
	sw.update(1.0, [])
	sw.next_rehit = 0.2
	_check("power-0 hit triggers", sw.take_hit(0.0) and got[0] == 3)
	_check("cool-down = the attack's re-hit time 0.2 s, consumed", absf(sw.cool - 0.2) < 0.001 and sw.next_rehit == 0.0, str(sw.cool))
	sw.update(0.25, [])
	_check("re-arms after its own 0.2 s (not 0.5 s)", sw.take_hit(1.0) and got[0] == 4)
	_check("no re-hit time: 0.5 s", absf(sw.cool - 0.5) < 0.001, str(sw.cool))
	quit(1 if fails else 0)
