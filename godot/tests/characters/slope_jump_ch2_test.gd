# V bug "can't jump on slopes in ch2": a jump from any map slope point of the real stage 00_01 (built by StageLoader, movers + overlay included) must leave the ground.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await th.setup()
	await process_frame
	var host := Node2D.new()
	root.add_child(host)
	var ld := StageLoader.new()
	ld.build(host, "00_01", [{"char": 1, "color": 0}], 0)
	await physics_frame
	var h: StageHit = ld.hit
	var p: Player = ld.players[0]
	p.use_script = true
	p.process_mode = Node.PROCESS_MODE_DISABLED
	print("movers ", h.movers.size(), " overlay ", h.overlay.size())
	var cases := 0
	var bad := 0
	for ty in h.h:
		for tx in h.w:
			var t := h.type_at(tx, ty)
			if (t & 0xc0) == 0 or (t & 1) == 0 or (t & 2) != 0: continue
			var x: int = tx * 16 + 8
			var y := ty * 16 + StageHit.slope_row(t, x)
			_setup(p, x, y)
			if not p._floor_below(x, y, true): continue
			p.script_in = Vector3(0, 1, 0)
			var top := y
			for i in 6:
				p._physics_process(1.0 / 60.0)
				top = mini(top, int(p.fy))
			cases += 1
			if y - top < 6:
				bad += 1
				if bad <= 12: print("bad tile %d,%d type %x rise %d ground %s" % [tx, ty, t, y - top, p.on_ground])
	th.check("cases exercised", cases > 0, str(cases))
	th.check("jump from slopes of the built stage leaves the ground (%d cases)" % cases, bad == 0, "%d bad" % bad)
	th.finish()

func _setup(p: Player, x: int, y: int) -> void:
	p.position = Vector2(x, y); p.fx = x; p.fy = y
	p.on_ground = true; p.vel = Vector2.ZERO
	p.air = Player.Air.NONE; p.air_jump_used = false
	p.slide_t = -1.0; p.dash_t = -1.0; p.land = 0; p.hp = p.max_hp
	p.script_in = Vector3.ZERO; p.jump_held = false
