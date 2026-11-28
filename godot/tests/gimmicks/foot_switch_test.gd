# Headless test: godot --headless --path godot --script res://tests/gimmicks/foot_switch_test.gd
# footSwitch (docs/gimmicks/footSwitch.md, checklist run 1 fix list 1, 2, 4): base frame 4 + plate frame 5 in layer 5 FRONT, plate offset -4 / 0 with the 0.1 s ramps,
# SE 0xe8 on press and release, contact by the body box on the top line, p0 == 0 press-only message (no placed switch uses it).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _stub(fx: float, fy: float) -> Node2D:   # the fields FootSwitch.is_contact reads
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar fx := 0.0\nvar fy := 0.0\nvar on_ground := true\nvar dead := false\nfunc col_box() -> Rect2:\n\treturn Rect2(-4, -44, 8, 43)\n"
	s.reload()
	var n: Node2D = s.new()
	n.fx = fx
	n.fy = fy
	return n

func _init() -> void:
	var sw := FootSwitch.new()
	sw.position = Vector2(100, 200)
	root.add_child(sw)
	sw.build()
	_check("base = frame 4 (-16, 0), plate = frame 5, plate drawn after the base", sw.base_spr != null and sw.base_spr.texture.resource_path.get_file() == "004.png" and sw.plate_spr.texture.resource_path.get_file() == "005.png" and sw.plate_spr.get_index() > sw.base_spr.get_index())
	_check("layer 5 FRONT", sw.z_index == DrawOrder.FRONT)
	_check("up: plate offset -4", sw.plate_offset() == -4.0 and sw.plate_spr.position == Vector2(-16, -4))
	var pressed := [0, 0]
	var sent := []
	sw.pressed.connect(func(): pressed[0] += 1)
	sw.toggled.connect(func(on): sent.append(on))
	# contact rule: the body box on the top line (x - 16 .. x + 16)
	var p := _stub(100 + 19.0, 200.0)   # body box (-4 .. 4) overlaps the box edge at x + 16: contact
	_check("body box touching the box edge counts (centre 3 px outside)", sw.is_contact([p]))
	p.fx = 100 + 21.0
	_check("clear of the box: no contact", not sw.is_contact([p]))
	p.fx = 100.0
	p.fy = 200.0 - 10.0
	_check("above the top line (jumping): no contact", not sw.is_contact([p]))
	p.fy = 200.0
	p.on_ground = false
	_check("not on the ground: no contact", not sw.is_contact([p]))
	p.on_ground = true
	SePlayer.played.clear()
	sw.step(0.01, [p])
	_check("contact: state 2, SE 0xe8", sw.state == 2 and SePlayer.cue(0xe8) in SePlayer.played)
	for i in 5:
		sw.step(0.01, [p])
	_check("going down: offset (1 - 10 t) x -4 (t = 0.05: -2)", absf(sw.plate_offset() + 2.0) < 0.01 and absf(sw.plate_spr.position.y + 2.0) < 0.01, str(sw.plate_offset()))
	for i in 6:
		sw.step(0.01, [p])
	_check("0.1 s: down, 0x20a (true) to the children, press signal once", sw.state == 3 and sent == [true] and pressed[0] == 1 and sw.plate_offset() == 0.0 and sw.down)
	SePlayer.played.clear()
	sw.step(0.01, [])
	_check("contact gone (p1 = 0): release, SE 0xe8 again", sw.state == 4 and SePlayer.cue(0xe8) in SePlayer.played)
	for i in 5:
		sw.step(0.01, [])
	_check("going up: offset 10 t x -4 (t = 0.05: -2)", absf(sw.plate_offset() + 2.0) < 0.01, str(sw.plate_offset()))
	for i in 6:
		sw.step(0.01, [])
	_check("0.1 s: up, 0x20a (false), plate -4", sw.state == 1 and sent == [true, false] and sw.plate_offset() == -4.0)
	# p0 == 0: no 0x20a, the press signal only
	var s0 := FootSwitch.new()
	s0.p0 = false
	root.add_child(s0)
	var sent0 := []
	var pressed0 := [0]
	s0.toggled.connect(func(on): sent0.append(on))
	s0.pressed.connect(func(): pressed0[0] += 1)
	s0.contact = true
	for i in 12:
		s0.step(0.01, [])
	s0.contact = false
	for i in 12:
		s0.step(0.01, [])
	_check("p0 == 0: the press signal fires once, no 0x20a on press or release", pressed0[0] == 1 and sent0.is_empty())
	# latching: stays down
	var sl := FootSwitch.new()
	sl.latch = true
	root.add_child(sl)
	sl.contact = true
	for i in 12:
		sl.step(0.01, [])
	sl.contact = false
	for i in 30:
		sl.step(0.01, [])
	_check("latching (p1): stays down after the contact is gone", sl.state == 3 and sl.down)
	# data: every placed footSwitch has p0 != 0 (the press-only 0x209 mode is unused)
	var p0_zero := 0
	var n := 0
	for sid in ["00_00", "00_01", "00_03", "00_04", "00_07", "00_08", "00_09", "00_10", "00_11"]:
		for hard in [false, true]:
			for o in StageObjects.load_data(sid, hard).objects:
				if o.name == "footSwitch":
					n += 1
					if not bool(o.fields.p0):
						p0_zero += 1
	_check("96 placed footSwitches (48 normal + 48 Hard), none with p0 == 0", n == 96 and p0_zero == 0, "%d / %d" % [n, p0_zero])
	print("DONE fails=", fails)
	quit(1 if fails else 0)
