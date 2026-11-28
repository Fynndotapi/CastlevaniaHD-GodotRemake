# Headless test: godot --headless --path godot --script res://tests/enemies/bat_contact_test.gd   (roadmap M1/15, ENEMY_AI.md "Bat", FACTS "OPD box table")
# Every OPD frame of the bat has exactly one box: by the box rule (EnemyBase.contact_boxes) that box is body AND contact. Checks every
# frame of armc02, contact damage on the box, no contact while the sprite is fading (alpha < 127.5), and no contact once dead.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var target := Node2D.new()
	root.add_child(target)
	var b := EnemyBat.new()
	b.position = Vector2(200, 200)
	b.facing = 1
	root.add_child(b)
	b.setup("res://assets/enemies/armc02", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/armc02/enemy.json")), target)
	b.active = false   # no flight: frames are shown one by one
	b.state = EnemyBat.S_FLY   # the fly state registers the OPD frame boxes (vt+0x9c 0x822c9138); other states a 10 x 10 region (bat_exe_test)
	var frames: Array = b.sf.get_meta("frames")
	var all_contact := true
	var all_damage := true
	var n_boxes := 0
	for i in frames.size():
		b.show_frame(i)
		var bx := b.boxes()
		n_boxes += bx.size()
		if bx.size() != 1:
			all_contact = false
			print("  frame ", i, " has ", bx.size(), " boxes")
			continue
		if b.contact_boxes() != bx:
			all_contact = false
		# rect centred on the one box: contact damage must land
		if b.contact_damage(Rect2(bx[0].get_center() - Vector2(4, 19.5), Vector2(8, 39)), 2.5, 5.0, 300.0) <= 0.0:
			all_damage = false
			print("  frame ", i, " box ", bx[0], " no contact damage")
	_check("bat frames: %d frames, %d boxes in total" % [frames.size(), n_boxes], frames.size() > 0 and n_boxes == frames.size())
	_check("every frame: its one box is contact (contact_boxes == boxes)", all_contact)
	_check("every frame: contact damages a player on the box", all_damage)
	# fading bat (alpha < 127.5): boxes off, so no contact
	b.show_frame(0)
	var on_box: Rect2 = b.boxes()[0]
	var rect := Rect2(on_box.get_center() - Vector2(4, 19.5), Vector2(8, 39))
	b.alpha_b = 100
	b.modulate.a = 100.0 / 255.0
	_check("fading bat (alpha 0.4): box off, no contact", b.contact_damage(rect, 2.5, 5.0, 300.0) == 0.0)
	b.alpha_b = 255
	b.modulate.a = 1.0
	_check("bat at full alpha: contact on the same rect", b.contact_damage(rect, 2.5, 5.0, 300.0) > 0.0)
	# dead bat: no contact
	b.kill()
	_check("dead bat: no contact", b.contact_damage(rect, 2.5, 5.0, 300.0) == 0.0)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
