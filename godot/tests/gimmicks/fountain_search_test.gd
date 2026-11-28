# Headless test: godot --headless --path godot --script res://tests/gimmicks/fountain_search_test.gd   (docs/roadmap/M1/37 fountain, 48 searchSwitch)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _stub() -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar search_state := 1\nvar dead := false\nvar gold := 0\nvar mp := 0.0\nvar max_mp := 100.0\nvar mp_recovery := 0.0\nvar inventory := []\n"
	s.reload()
	return s.new()

func _init() -> void:
	GameInput.setup()
	var p := _stub()
	root.add_child(p)
	var so := StageObjects.new()
	so.data = StageObjects.load_data("00_00")
	so.players = [p]
	root.add_child(so)
	var fountains := []
	var search: GimmickSearchSwitch
	for o in so.data.get("objects", []):
		if o.name == "menuSwitch":
			fountains.append(GimmickFountain.add_to(so, o))
		elif o.name == "searchSwitch":
			search = GimmickSearchSwitch.add_to(so, o)
	_check("4 fountains in stage00_00", fountains.size() == 4, str(fountains.size()))
	await physics_frame

	# fountain: default box +-48 x 80, prompt only inside, RT opens the Grimoire, B closes it
	var f: GimmickFountain = fountains[0]
	var pressed := [false]
	f.use_pressed = func() -> bool: return pressed[0]
	var opened := []
	f.opened.connect(func(pl): opened.append(pl))
	_check("fountain default box", f.half_w == 48 and f.box_h == 80)
	_check("draw order: sparkles behind the book, kira over the book, rings over the kira (depths 0 / 5000 / 5032.768 / 5065.536)", f.pedestal.z_index == f.book.z_index and f.kira.z_index == f.book.z_index and f.kira.get_index() > f.book.get_index() and f.ring_node.z_index > f.kira.z_index and f.sparks[0].spr.z_index < f.book.z_index)
	p.position = f.position + Vector2(100, 0)
	await physics_frame
	_check("no prompt outside", not f.prompt.visible)
	pressed[0] = true
	await physics_frame
	_check("RT outside does nothing", opened.is_empty() and not f.menu_open)
	pressed[0] = false
	p.position = f.position + Vector2(47, 0)
	await physics_frame
	_check("prompt inside (edge)", f.prompt.visible and f.prompt.text == "Open book")
	p.position = f.position + Vector2(0, -81)
	await physics_frame
	_check("no prompt above the box", not f.prompt.visible)
	p.position = f.position + Vector2(0, -70)
	SePlayer.played.clear()
	pressed[0] = true
	await physics_frame
	pressed[0] = false
	_check("RT inside plays SE 0xdd (the player's RT handler 0x825a1168)", SePlayer.played.has(SePlayer.cue(0xdd)), SePlayer.cue(0xdd))
	_check("RT inside opens the menu", f.menu_open and opened.size() == 1 and opened[0] == p)
	_check("open sets menu mode 1 (book opens after 0.6 s, tests/ui/grimoire_test.gd)", GameInput.menu_mode == 1)
	pressed[0] = true
	await physics_frame
	pressed[0] = false
	_check("RT while open does nothing more", opened.size() == 1)
	var lo := 99
	var hi := 0
	for i in 400:   # 0x825c08c8(12, 20): rand % 8 + 12 = 12..19, never 20
		f._respawn_spark(f.sparks[0])
		lo = mini(lo, f.sparks[0].count)
		hi = maxi(hi, f.sparks[0].count)
	_check("sparkle frame budget 12..19 (hi excluded)", lo == 12 and hi == 19, "%d..%d" % [lo, hi])
	f.close_menu()   # B on the Grimoire's top list
	_check("close: menu mode back to 0, not open", not f.menu_open and GameInput.menu_mode == 0)

	# searchSwitch #104 of stage00_00: rect 32x32 at (480,1312), mode 0, item cat 14 + 2 = 7323 at (384,1256)
	_check("searchSwitch params", search.mode == 0 and search.size == Vector2(32, 32) and search.item == 7323 and search.item_pos == Vector2(384, 1256), "%s %s %s" % [search.mode, search.item, search.item_pos])
	p.position = Vector2(480 + 40, 1312)
	await physics_frame
	_check("outside: not fired", not search.done)
	var before := so.pickups.size()
	p.position = Vector2(480 + 10, 1312 + 10)
	await physics_frame
	_check("inside: fired, pickup placed", search.done and so.pickups.size() == before + 1)
	var pk: Pickup = so.pickups[-1]
	_check("item at p5,p6, persistent, not snapped", pk.id == 7323 and pk.position == Vector2(384, 1256) and pk.persistent)
	await physics_frame
	_check("fires once", so.pickups.size() == before + 1)

	# modes
	var cases := {1: [7, 8, 9, 10, 0x18], 2: [10], 3: [0x21], 4: [0xc], 5: [0x16], 6: [0x16, 0x17, 0x18, 0x19, 10]}
	var ok := true
	for m in cases:
		for st in range(0, 0x30):
			if GimmickSearchSwitch.mode_matches(m, st) != (st in cases[m]):
				ok = false
	_check("mode table", ok and GimmickSearchSwitch.mode_matches(0, 99) and not GimmickSearchSwitch.mode_matches(7, 1))

	# state-gated switch: stage00_02 #89 mode 5 = dive kick only
	var d2 := StageObjects.load_data("00_02")
	var s2: GimmickSearchSwitch
	var so2 := StageObjects.new()
	so2.players = [p]
	root.add_child(so2)
	for o in d2.objects:
		if o.name == "searchSwitch":
			s2 = GimmickSearchSwitch.add_to(so2, o)
	_check("stage02 mode 5", s2.mode == 5)
	p.position = s2.position
	p.search_state = 1
	s2.update(0.016, [p])
	_check("mode 5 ignores standing", not s2.done)
	p.search_state = 0x16
	s2.update(0.016, [p])
	_check("mode 5 fires on dive kick", s2.done)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
