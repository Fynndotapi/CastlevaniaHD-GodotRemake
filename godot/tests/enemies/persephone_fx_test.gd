# Headless test: godot --headless --path godot --script res://tests/enemies/persephone_fx_test.gd   (docs/enemies/pros.md)
# k 1 hop velocity, the afterimage trail of the charge (0x82250a78 / 0x82233d28 / 0x82233de8) and the death piece emitter (0x82346980):
# values, and that every effect frees itself (the pieces even when Persephone is freed first).
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	target.position = Vector2(150, 200)
	root.add_child(target)
	var stage := Node2D.new()
	root.add_child(stage)
	var p := EnemyPersephone.new()
	p.position = Vector2(100, 200)
	p.facing = 1
	stage.add_child(p)
	p.setup("res://assets/enemies/pros", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/pros/enemy.json")), target)
	for i in 3: await physics_frame
	# k 1: vel = 120 (dir sin 165 deg, -sin 75 deg)
	p.k = 1
	p.vel = Vector2(sin(EnemyPersephone.LUNGE_ANGLES.x) * p.facing, -sin(EnemyPersephone.LUNGE_ANGLES.y)) * EnemyPersephone.SPEED_LUNGE
	th.check("k 1 hop velocity (31.06, -115.91)", absf(p.vel.x - 31.058) < 0.01 and absf(p.vel.y + 115.911) < 0.01, str(p.vel))
	# trail: start, move, ghosts every 0.05 s within 0.3 s, newest brightest
	var tr: AfterimageTrail = p.trail
	th.check("trail object exists, hidden", tr != null and not tr.shown)
	tr.start(0.3, 1.0, 0.05)
	for i in 30:
		p.position.x += 2.0
		await process_frame
	var g := tr.ghosts()
	var span: float = minf(tr.clock - tr.samples[0].t, 0.3)
	th.check("one ghost per 0.05 s of recorded path (life 0.3)", absi(g.size() - int(span / 0.05)) <= 1 and g.size() <= 6, "%d ghosts, span %.3f" % [g.size(), span])
	th.check("ghost alpha = 0.5 f, newest first", g.size() > 1 and g[0].f > g[g.size() - 1].f and g[0].f <= 1.0, str(g.map(func(x): return snappedf(x.f, 0.01))))
	th.check("ghosts lag behind her", g.size() > 0 and g[0].pos.x < p.global_position.x and g[g.size() - 1].pos.x < g[0].pos.x, str(g.map(func(x): return x.pos.x)))
	tr.hide_trail()
	th.check("hidden: no ghosts", tr.ghosts().is_empty())
	# death pieces: an emitter in the stage, 2.5 s of spawns, frees itself; Persephone freed first
	p.kill()
	await process_frame
	var fx: FxPieces = p.pieces
	th.check("death starts the piece emitter in the stage", fx != null and fx.get_parent() == stage and fx.textures.size() == 4)
	p.queue_free()
	# FxPieces runs on process time (dt), so watch its own clock instead of counting frames: it spawns for 2.5 s. `pieces` keeps dead pieces
	# until the emitter ends, so spawns are the growth steps of that list and the live count is the entries still alive.
	var spawn_sizes: Array[int] = []
	var spawn_clocks: Array[float] = []
	var first_at_once := not fx.pieces.is_empty()   # spawn timer starts at 0.21: the first spawn is in the emitter's first update
	var seen := fx.pieces.size()
	var alive_peak := 0
	var wall0 := Time.get_ticks_msec()
	while is_instance_valid(fx) and fx.clock < fx.duration + 0.1 and Time.get_ticks_msec() - wall0 < 30000:
		await process_frame
		if not is_instance_valid(fx):
			break
		if fx.pieces.size() > seen:
			spawn_sizes.append(fx.pieces.size() - seen)
			spawn_clocks.append(fx.clock)
			seen = fx.pieces.size()
		alive_peak = maxi(alive_peak, fx.pieces.filter(func(q): return q.alive).size())
	var gaps_ok := true
	for i in range(1, spawn_clocks.size()):
		gaps_ok = gaps_ok and spawn_clocks[i] - spawn_clocks[i - 1] >= fx.interval - 0.0001
	var sizes_ok := not spawn_sizes.is_empty()
	for n in spawn_sizes:
		sizes_ok = sizes_ok and n >= 1 and n <= 3
	th.check("pieces spawn 1..3 at a time", sizes_ok, str(spawn_sizes))
	th.check("first spawn at once, the rest no more often than every 0.2 s", first_at_once and gaps_ok, str(spawn_clocks))
	th.check("2.5 s of spawning: 8..12 more spawns (0.2 s apart, a slow frame stretches a gap)", spawn_sizes.size() >= 8 and spawn_sizes.size() <= 12, str(spawn_sizes.size()))
	th.check("live pieces at once: 5..18 (each lives 1 s)", alive_peak >= 5 and alive_peak <= 18, str(alive_peak))
	th.check("trail freed with its owner", not is_instance_valid(tr))
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(fx) and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	th.check("emitter frees itself after the last piece (~3.5 s)", not is_instance_valid(fx))
	th.finish()
