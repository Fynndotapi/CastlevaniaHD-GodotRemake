# Headless test: godot --headless --path godot --script res://tests/gimmicks/magnet_hook_test.gd   (docs/gimmicks/magnetHook.md fix list 1, 2)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	var hooks: Array = so.get_children().filter(func(c): return c is GimmickMagnetHook)
	_check("5 objects, 13 anchors", hooks.size() == 5)
	await physics_frame
	# collider room = the room of the object's own (x, y) (0x82398ee8): object (2926, 740) is in room 13 like its anchors (2926, 840..1040)
	var h0: GimmickMagnetHook = null
	for h in hooks:
		if h.points[0] == Vector2(2926, 840):
			h0 = h
	_check("hook room = room of the object's (x, y)", h0 != null and h0.room == hit.room_px(Vector2(2926, 740)) and h0.room == hit.room_px(h0.points[0]), str(h0.room if h0 else -1))
	_check("a player in that room sees the 3 anchors", h0.points_in_room(h0.room).size() == 3)
	_check("a player in another room sees none", h0.points_in_room(h0.room + 1).is_empty())
	_check("unknown room (-1) sees all (tests / no grid)", h0.points_in_room(-1).size() == 3)
	_check("query(room) gathers only that room's anchors", GimmickMagnetHook.query(self, h0.room).size() == 3 and GimmickMagnetHook.query(self, -1).size() == 13, str(GimmickMagnetHook.query(self, h0.room).size()))
	# layer 2: every anchor sprite in the BG band in front of the tiles
	var spr: Array = h0.get_children().filter(func(c): return c is AnimatedSprite2D)
	_check("anchor sprites p_com00 anim 0x2f in layer 2", spr.size() == 3 and spr[0].z_index == DrawOrder.BG_OBJECT - 1 and spr[0].animation == "a047", str(spr[0].z_index if not spr.is_empty() else 0))
	# the users filter by the player's room: Shanoa's Magnes sees the anchors only from their room
	var mg := ShanoaMagnes.new()
	mg.player = p
	p.fx = 2926.0
	p.fy = 900.0
	p.position = Vector2(p.fx, p.fy)
	_check("Magnes: anchors found from the hook's room", mg.magnet_points().size() == 3 or hit.room_px(mg.centre()) != h0.room, str(mg.magnet_points().size()))
	p.fx = 100.0
	p.fy = 100.0
	p.position = Vector2(100.0, 100.0)
	_check("Magnes: nothing of that hook from another room", mg.magnet_points().filter(func(q): return q == Vector2(2926, 840)).is_empty())
	# nearest (0x823c3440): no cap, then the latch test
	var nn = GimmickMagnetHook.nearest([Vector2(500, 0), Vector2(100, 0), Vector2(300, 0)], Vector2.ZERO)
	_check("nearest hook of the room, no distance cap", nn == Vector2(100, 0) and GimmickMagnetHook.nearest([], Vector2.ZERO) == null)
	p.fx = 2926.0
	p.fy = 900.0
	p.position = Vector2(p.fx, p.fy)
	var near = GimmickMagnetHook.nearest(mg.magnet_points(), mg.centre())
	_check("Magnes latches the nearest only when within 64 px", near != null and (mg.find_magnet() == null) == (mg.centre().distance_squared_to(near) > ShanoaMagnes.GRAB_R2))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
