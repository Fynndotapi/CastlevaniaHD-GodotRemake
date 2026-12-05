# Original upward probes: host 0x824556b8 -> 0x824557e8.
# Exercise actual map slopes where the body overlaps uphill floor but the head is clear.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	GameInput.setup()
	_probe_cases()
	var paths: Array[String] = []
	for dir in DirAccess.get_directories_at("res://assets"):
		if not dir.begins_with("stage"): continue
		for file in DirAccess.get_files_at("res://assets/" + dir):
			if file.ends_with("_hit.bin"): paths.append("res://assets/" + dir + "/" + file)
	var total := 0
	for path in paths:
		var h := StageHit.load_bin(path)
		var p := Player.new()
		p.process_mode = Node.PROCESS_MODE_DISABLED
		p.hit = h; p.use_script = true
		root.add_child(p)
		await process_frame
		var cases := 0
		var blocked := 0
		var first := Vector2.ZERO
		for ty in h.h:
			for tx in h.w:
				var t := h.type_at(tx, ty)
				if (t & 0xc0) == 0 or (t & 1) == 0 or (t & 2) != 0: continue
				for dx in [2, 7, 12]:
					var x: int = tx * 16 + dx
					var y := ty * 16 + StageHit.slope_row(t, x)
					p.position = Vector2(x, y); p.fx = x; p.fy = y
					p.on_ground = true; p.vel = Vector2.ZERO
					p.air = Player.Air.NONE; p.air_jump_used = false
					p.slide_t = -1.0; p.dash_t = -1.0; p.land = 0
					p.script_in = Vector3.ZERO; p.jump_held = false
					if not p._floor_below(x, y, true) or not p._blocked(x, y - 1): continue
					var clear := true
					for rise in range(1, 7):
						if not _head_clear(p, x, y - rise): clear = false
					if not clear: continue
					p.script_in = Vector3(0, 1, 0)
					p._physics_process(Player.DT)
					cases += 1
					if p.fy >= y:
						blocked += 1
						if first == Vector2.ZERO: first = Vector2(x, y)
		if cases > 0:
			total += cases
			th.check(path.get_file() + " upward travel at %d exposed slope points" % cases, blocked == 0, "%d blocked; first %s" % [blocked, first])
		p.queue_free(); await process_frame
	th.check("real map slope cases exercised", total > 0, str(total))
	th.finish()

func _probe_cases() -> void:
	var p := Player.new()
	var h := StageHit.new()
	h.w = 20; h.h = 20; h.data.resize(h.w * h.h * 2)
	p.hit = h
	var y := 160 - int(p.col_box().position.y) + 1
	h.set_grid_type(10, 10, 3)
	th.check("solid ceiling still blocks", p._ceiling_blocked(164, y))
	h.set_grid_type(10, 10, 0x21)
	th.check("one-way floor permits upward travel", not p._ceiling_blocked(164, y))
	h.set_grid_type(10, 10, 0x41)
	th.check("floor slope permits upward travel", not p._ceiling_blocked(164, y))
	h.set_grid_type(10, 10, 0x43)
	th.check("ceiling slope blocks on its solid side", p._ceiling_blocked(164, y))
	h.set_grid_type(10, 10, 0)
	th.check("empty space permits upward travel", not p._ceiling_blocked(164, y))
	p.free()

func _head_clear(p: Player, x: int, y: int) -> bool:
	var b := p.col_box()
	var left := x + int(b.position.x) + 1
	var right := x + int(b.end.x) - 1
	var xx := left
	while true:
		var yy := y + int(b.position.y) - 1
		var t := p.hit.tile_px(xx, yy)
		if (t & 2) != 0 and (t & 0xc0) == 0: return false
		if ((t & 2) != 0 or (t & 1) == 0) and p.hit.ceil_ofs(xx, yy) != 0: return false
		if xx >= right: return true
		xx = mini(xx + 16, right)
	return true
