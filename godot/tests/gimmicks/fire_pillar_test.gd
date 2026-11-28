# Headless test: godot --headless --path godot --script res://tests/gimmicks/fire_pillar_test.gd   (docs/roadmap/M1/58, docs/gimmicks/firePillar.md)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _run(g: GimmickFirePillar, secs: float) -> void:
	for i in int(secs * 60.0 + 0.5):
		g.step(1.0 / 60.0)

func _init() -> void:
	GameInput.setup()
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	var g: GimmickFirePillar = so.nodes_by_index[109]
	g.set_physics_process(false)
	_check("params: type 0 up, mode 0, on 5.0 s / off 2.0 s", g.type == 0 and g.mode == 0 and g.t_on == 5.0 and g.t_off == 2.0 and g.on, "%d %d %s %s" % [g.type, g.mode, g.t_on, g.t_off])
	_check("origin 8 px above the object", g.origin == Vector2(3552, 1928), str(g.origin))
	_check("length scanned to the first solid tile (16 px steps from the 8 px offset)", g.length % 16 == 8 and g.length >= 8 and g.length < 520, str(g.length))
	_check("segments = ceil(length / 20)", g.segs.size() == (g.length + 19) / 20, str(g.segs.size()))
	_check("no damage before the 3 start frames", g.hit_rects().is_empty())
	_run(g, 0.1)
	_check("ON after start; zone from 10 px to the full length", g.state == 3 and g.on and g.lo == 10.0 and absf(g.hi - g.length) < 70.0, "lo=%.1f hi=%.1f len=%d" % [g.lo, g.hi, g.length])
	var r: Rect2 = g.hit_rects()[0]
	_check("zone is 56 px wide, rises from the base", r.size.x == 56.0 and r.end.y <= 1928.0 - 9.0 and r.position.x == 3552.0 - 28.0, str(r))
	_check("percent attack 10, flags 0x30101", g.atk == 10.0 and g.flags == 0x30101 and g.harmful)
	_run(g, 5.0)
	_check("off after 5 s on", g.state == 4 and not g.on, "state=%d t=%.2f" % [g.state, g.timer])
	_run(g, 0.05)
	_check("trailing edge leaves the base while the flame drains (lo > 10)", g.lo > 11.0 and not g.hit_rects().is_empty(), "lo=%.1f hi=%.1f" % [g.lo, g.hi])
	_run(g, 1.0)
	_check("flame gone: no zone", g.hit_rects().is_empty() or g.lo >= g.hi, "lo=%.1f hi=%.1f" % [g.lo, g.hi])
	_run(g, 1.0)
	_check("on again after 2 s off", g.on and g.state == 3, "state=%d t=%.2f" % [g.state, g.timer])
	# mode 3 (stage 00_01): follows the switch, p5 = 1 s delay on, p4 = 0 off
	var o := {"x": 400, "y": 400, "params": [0, 160, 3, 1, 0, 1065353216]}
	var m := GimmickFirePillar.add_to(so, o)
	m.set_physics_process(false)
	_check("mode 3 starts on, length 160", m.mode == 3 and m.on and m.length == 160 and m.t_on == 0.0 and m.t_off == 1.0)
	_run(m, 0.2)
	_check("mode 3 stays on without a message", m.on and m.state == 3)
	m.message(true)   # switch pressed: differs from the start state -> off (p4 = 0 s)
	_run(m, 0.1)
	_check("pressed -> off at once", not m.on and m.state == 4, "state=%d" % m.state)
	m.message(false)
	_run(m, 0.5)
	_check("released -> back on only after p5 = 1 s", not m.on and m.state == 5, "state=%d" % m.state)
	_run(m, 0.6)
	_check("on after 1 s", m.on and m.state == 3)
	g.message(true)
	_check("mode 0 ignores messages", g.want == true)
	# draw layers: the base in FRONT, the particles in the layer-3 band in index order
	_check("base frame 0 in layer 5 FRONT, particles in the layer-3 band", g.base_spr.z_index == DrawOrder.FRONT and g.segs[0].spr.z_index == DrawOrder.EFFECT_ORTHO and g.segs[0].spr.get_index() < g.segs[1].spr.get_index())
	# SE loop 0x114 while ON, refreshed every 1.0 s, stopped when OFF
	var q := GimmickFirePillar.add_to(so, {"x": 600, "y": 400, "params": [0, 160, 0, 1, 1077936128, 1065353216]})
	q.set_physics_process(false)
	SePlayer.played.clear()
	_run(q, 0.1)
	_check("loop SE 0x114 starts when ON", SePlayer.played.count(SePlayer.cue(0x114)) == 1, str(SePlayer.played))
	_run(q, 0.5)
	_check("not retriggered inside the second", SePlayer.played.count(SePlayer.cue(0x114)) == 1)
	_run(q, 0.5)
	_check("refreshed after 1 s (re-posted if the handle ended)", q.on and SePlayer.played.count(SePlayer.cue(0x114)) == 2, str(SePlayer.played.count(SePlayer.cue(0x114))))
	_run(q, 2.0)   # ON 3.0 s -> OFF
	_check("OFF stops the loop", not q.on and q._loop == null and q._loop_t == 0.0)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
