# Headless test: godot --headless --path godot --script res://tests/enemies/persephone_fx_test.gd   (docs/enemies/pros.md)
# k 1 hop velocity, the afterimage trail of the charge (0x82250a78 / 0x82233d28 / 0x82233de8) and the death piece emitter (0x82346980):
# values, and that every effect frees itself (the pieces even when Persephone is freed first).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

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
	_check("k 1 hop velocity (31.06, -115.91)", absf(p.vel.x - 31.058) < 0.01 and absf(p.vel.y + 115.911) < 0.01, str(p.vel))
	# trail: start, move, ghosts every 0.05 s within 0.3 s, newest brightest
	var tr: AfterimageTrail = p.trail
	_check("trail object exists, hidden", tr != null and not tr.shown)
	tr.start(0.3, 1.0, 0.05)
	for i in 30:
		p.position.x += 2.0
		await process_frame
	var g := tr.ghosts()
	var span: float = minf(tr.clock - tr.samples[0].t, 0.3)
	_check("one ghost per 0.05 s of recorded path (life 0.3)", absi(g.size() - int(span / 0.05)) <= 1 and g.size() <= 6, "%d ghosts, span %.3f" % [g.size(), span])
	_check("ghost alpha = 0.5 f, newest first", g.size() > 1 and g[0].f > g[g.size() - 1].f and g[0].f <= 1.0, str(g.map(func(x): return snappedf(x.f, 0.01))))
	_check("ghosts lag behind her", g.size() > 0 and g[0].pos.x < p.global_position.x and g[g.size() - 1].pos.x < g[0].pos.x, str(g.map(func(x): return x.pos.x)))
	tr.hide_trail()
	_check("hidden: no ghosts", tr.ghosts().is_empty())
	# death pieces: an emitter in the stage, 2.5 s of spawns, frees itself; Persephone freed first
	p.kill()
	await process_frame
	var fx: FxPieces = p.pieces
	_check("death starts the piece emitter in the stage", fx != null and fx.get_parent() == stage and fx.textures.size() == 4)
	p.queue_free()
	var peak := 0
	for i in 120:
		await process_frame
		if is_instance_valid(fx): peak = maxi(peak, fx.pieces.size())
	_check("pieces spawn every 0.2 s (1..3 each)", peak >= 5 and peak <= 18, str(peak))
	_check("trail freed with its owner", not is_instance_valid(tr))
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(fx) and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	_check("emitter frees itself after the last piece (~3.5 s)", not is_instance_valid(fx))
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
