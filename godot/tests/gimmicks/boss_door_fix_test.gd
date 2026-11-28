# Headless test: godot --headless --path godot --script res://tests/gimmicks/boss_door_fix_test.gd
# bossDoor (docs/gimmicks/bossDoor.md, checklist run 1 fix list 1-4): the solid collider box follows fc, the texture's bottom fc part is drawn (floor door flipped),
# SE 0xf2 at the start of both the opening and the closing, every door forced open once the boss has finished.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _door(so: StageObjects, x: int, y: int, snap: String, hold: float) -> StageObjects.BossDoor:
	var n := so.boss_doors.size()
	so._add_boss_door({"x": x, "y": y, "index": 900 + n, "fields": {"snap": snap, "p1": hold}})
	return so.boss_doors[n]

func _run(so: StageObjects, secs: float) -> void:
	for i in int(round(secs * 60.0)):
		so._physics_process(1.0 / 60.0)

func _init() -> void:
	var h := StageHit.new()
	h.w = 40
	h.h = 40
	h.data.resize(40 * 40 * 2)
	for x in 40:
		h.data[(0 * 40 + x) * 2 + 1] = 3     # ceiling row 0
		h.data[(38 * 40 + x) * 2 + 1] = 3    # floor from row 38
		h.data[(39 * 40 + x) * 2 + 1] = 3
	var so := StageObjects.new()
	so.hit = h
	root.add_child(so)
	var fl := _door(so, 160, 600, "floor", 0.5)
	var ce := _door(so, 320, 40, "ceiling", 0.5)
	_check("anchors: floor door on the floor line (608), ceiling door under the ceiling (16)", fl.ty0 == 608 and ce.ty0 == 16 and not fl.ceil and ce.ceil, "%d %d" % [fl.ty0, ce.ty0])
	# collider over the drawn extent
	_check("closed: the collider box is 16 x 64 from the anchor (floor door upward, ceiling door downward)", fl.collider.rect() == Rect2(160, 544, 16, 64) and ce.collider.rect() == Rect2(320, 16, 16, 64) and fl.collider.solid_kind() and fl.collider.active())
	_check("the solid box is a StageHit mover: solid inside, free outside", h.solid(168, 560) and not h.solid(168, 530) and h.solid(328, 70) and not h.solid(328, 90))
	# draw: bottom fc part of the texture, floor door flipped
	var th: int = fl.tex_h
	_check("closed floor door: whole texture, flipped vertically, drawn upward from the anchor", fl.region_rect == Rect2(0, 0, 16, th) and fl.flip_v and fl.position.y == 608 - th, str(fl.region_rect))
	_check("closed ceiling door: whole texture, not flipped, drawn downward from the anchor", ce.region_rect == Rect2(0, 0, 16, th) and not ce.flip_v and ce.position.y == 16)
	fl.fc = 0.5
	ce.fc = 0.5
	fl._apply()
	ce._apply()
	var vis := int(0.5 * th)
	_check("fc 0.5: the texture's BOTTOM half (rows 1 - fc .. 1), bottom row at the free end", fl.region_rect == Rect2(0, th - vis, 16, vis) and ce.region_rect == Rect2(0, th - vis, 16, vis))
	_check("fc 0.5: the floor door's top is 32 px above the floor, the ceiling door's bottom 32 px below the anchor", fl.position.y == 608 - vis and ce.position.y == 16)
	_check("the collider follows fc (32 px)", fl.collider.rect() == Rect2(160, 576, 16, 32) and ce.collider.rect() == Rect2(320, 16, 16, 32))
	# sounds: 0xf2 at the start of the opening and of the closing
	fl.fc = 1.0
	fl.state = 3
	fl._apply()
	SePlayer.played.clear()
	fl.message(true)   # 0x20a byte 1: open
	fl.step(0.01)
	_check("opening starts: SE 0xf2", fl.state == 2 and SePlayer.cue(0xf2) in SePlayer.played, SePlayer.cue(0xf2))
	SePlayer.played.clear()
	fl.message(false)  # close request while opening -> hold
	for i in 3:
		fl.step(0.01)
	_check("hold state 4, no sound yet", fl.state == 4 and not (SePlayer.cue(0xf2) in SePlayer.played))
	for i in 60:
		fl.step(0.01)
	_check("hold over: closing starts with SE 0xf2", fl.state == 3 and SePlayer.cue(0xf2) in SePlayer.played)
	# the collider box ends when fully open
	fl.fc = 0.0
	_check("fully open: the collider is inactive", not fl.collider.active())
	# forced open: the boss-finished flag
	var d2 := _door(so, 480, 600, "floor", 0.0)
	ce.fc = 1.0
	ce.state = 3
	ce.req_closed = true
	_run(so, 0.3)
	_check("no boss placed: the flag is not set, doors stay closed", not so.boss_flag and ce.fc == 1.0 and d2.fc == 1.0)
	var fake := Node.new()
	fake.set_script(_boss_script())
	root.add_child(fake)
	so.bosses.append(fake)
	_run(so, 0.2)
	_check("boss alive: doors stay closed", not so.boss_flag and ce.fc == 1.0)
	fake.finished = true
	_run(so, 0.1)
	_check("boss finished: flag 0x80 set, every door requests open", so.boss_flag and ce.state == 2 and d2.state == 2)
	_run(so, 1.0)
	_check("every door opens (fc 0) and stays open", ce.fc == 0.0 and d2.fc == 0.0 and not h.solid(328, 70))
	ce.message(false)   # a footSwitch release (close request) cannot close it again
	_run(so, 2.0)
	_check("a close request does not close it again after the boss", ce.fc == 0.0 and d2.fc == 0.0)
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _boss_script() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node\nvar finished := false\nvar removed := false\n"
	s.reload()
	return s
