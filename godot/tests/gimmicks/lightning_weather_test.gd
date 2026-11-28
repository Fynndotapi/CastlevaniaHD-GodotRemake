# Headless: godot --headless --path godot --script res://tests/gimmicks/lightning_weather_test.gd   (docs/gimmicks/lightningWeather.md build list 1-6)
extends SceneTree
var fails := 0
const DT := 1.0 / 600.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _run_for(g: GimmickLightningWeather, secs: float) -> void:
	for i in int(round(secs / DT)):
		g.update(DT)

func _mk() -> GimmickLightningWeather:
	var so := Node2D.new()
	root.add_child(so)
	var g := GimmickLightningWeather.add_to(so, {"x": 0, "y": 0, "params": []})
	g.set_physics_process(false)
	g.view_size = func(): return Vector2(1280, 720)
	return g

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	GameInput.setup()
	SePlayer.enabled = false
	# real placement: 00_08 index 31, child of searchSwitch 30; its trigger stops the storm
	var hit := StageHit.load_bin("res://assets/stage00_08/stage00_08_hit.bin")
	var p1 := Player.new()
	root.add_child(p1)
	p1.set_physics_process(false)
	p1.hit = hit
	for hard in [false, true]:
		var rso := StageObjects.new()
		root.add_child(rso)
		rso.setup(hit, "00_08", [p1], hard)
		rso.process_mode = Node.PROCESS_MODE_DISABLED
		var lw: Node = null
		for c in rso.get_children():
			if c is GimmickLightningWeather:
				lw = c
		var sw = rso.nodes_by_index.get(30)
		_check("00_08 %s: one lightningWeather (index 31), parent searchSwitch 30" % ("Hard" if hard else "Normal"), lw != null and rso.nodes_by_index.get(31) == lw and sw is GimmickSearchSwitch)
		if lw != null and sw != null:
			_check("active until the parent's trigger, then stopped", lw.active)
			sw.triggered.emit()
			_check("0x209 from the searchSwitch: active = false", not lw.active)
		rso.queue_free()
	var g := _mk()
	_check("not breakable / no hit (rule 9)", not g.has_method("take_player_hit") and not g.has_method("hurt_rect"))
	_check("layers: far backdrop layer above the _far picture (-10), silhouette in front of the effects", g.layer.layer == -9 and g.silhouette.z_index > DrawOrder.EFFECT)
	_check("3 clouds at the start points, alpha 255, scale 1, cloud timer 15, active", g.clouds.size() == 3 and g.clouds[0].x == 1311.0 and g.clouds[0].y == -511.0 and g.clouds[1].x == 1216.0 and g.clouds[2].y == -438.0 and g.clouds[0].alpha == 255 and g.cloud_t == 15.0 and g.active)
	_check("7 textures, sizes 1856 x 1056 / 3712 x 2112 / 320 x 784 / 320 x 832 / 480 x 368", g.textures.size() == 7 and g.textures[0].get_width() == 1856 and g.textures[1].get_width() == 3712 and g.textures[2].get_height() == 784 and g.textures[3].get_height() == 832 and g.textures[4].get_width() == 480)
	# interval
	var lo := 99.0
	var hi := 0.0
	for i in 2000:
		var v: float = g._interval()
		lo = minf(lo, v)
		hi = maxf(hi, v)
	_check("strike interval = (rand % 31) x 0.1 + 3: 3.0 .. 6.0", lo >= 3.0 - 1e-6 and hi <= 6.0 + 1e-6 and hi > 5.8 and lo < 3.2, "%.2f .. %.2f" % [lo, hi])
	# state machine and the intro pattern
	g.intro_running = func(): return true
	g.update(DT)
	_check("state 0 -> 1 on the first update", g.state == 1 and g.steps.is_empty())
	g.update(DT)
	_check("state 1 -> 2: intro pattern queued (4 steps), timer 0", g.state == 2 and g.steps.size() == 4 and g.strike_t == 0.0 and g.strike_interval >= 3.0 and g.strike_interval <= 6.0)
	var t := 2.0 * DT
	var flash1_seen := false
	var flash2_seen := false
	var bolt_seen := false
	var alpha_first := -1
	while t < 3.39:
		g.update(DT)
		t += DT
	_check("no flash before 3.4 s", g.brightest() == null)
	while t < 3.42:
		g.update(DT)
		t += DT
	var b = g.brightest()
	_check("flash 1 at 3.4 s: thunder_white at (0, 0), alpha 255 -> fading", b != null and b.tex == 0 and b.x == 0.0 and b.y == 0.0 and b.alpha >= 240 and b.alpha <= 255, str(b))
	_check("intro flash carries the silhouette flag (stage intro)", b != null and b.sil and g.sil_alpha() == b.alpha and g.silhouette.visible)
	while t < 3.7:
		g.update(DT)
		t += DT
	b = g.brightest()
	_check("fade alpha = (b - t) / b x 255: about 127 at 3.7 s", b != null and absf(b.alpha - 127) <= 8, str(b.alpha if b != null else -1))
	while t < 4.05:
		g.update(DT)
		t += DT
	b = g.brightest()
	_check("flash 2 at 4.0 s", b != null and b.tex == 0 and b.alpha >= 200, str(b.alpha if b != null else -1))
	while t < 4.85:
		g.update(DT)
		t += DT
	b = g.brightest()
	_check("bolt at 4.8 s: texture 2 or 3, alpha near 255", b != null and (b.tex == 2 or b.tex == 3) and b.alpha >= 200 and not b.sil, str(b))
	_check("no clap yet", g.claps == 0)
	while t < 5.02:
		g.update(DT)
		t += DT
	_check("clap at 5.0 s plays SE_BG_THUNDER2 (0x171)", g.claps == 1 and "SE_BG_THUNDER2" in SePlayer.played)
	while t < 5.9:
		g.update(DT)
		t += DT
	_check("intro steps all done by 5.8 s: list empty, nothing drawn, silhouette hidden", g.steps.is_empty() and g.brightest() == null and not g.silhouette.visible)
	# random patterns: 4 kinds, step lists as in the doc, at the interval
	g.intro_running = func(): return false
	var made := {}
	for p in 4:
		g.steps.clear()
		g.queue_pattern(p)
		made[p] = g.steps.size()
	_check("pattern step counts 3 / 4 / 2 / 4", made[0] == 3 and made[1] == 4 and made[2] == 2 and made[3] == 4, str(made))
	g.steps.clear()
	g.queue_pattern(0)
	_check("pattern 0 = flash 0 / 0.4+, bolt 1.2 / 0.3+, clap 1.2+", g.steps[0].kind == 0 and g.steps[0].a == 0.0 and g.steps[0].b >= 0.4 and g.steps[0].b <= 1.2 + 1e-6 and g.steps[1].kind == 1 and g.steps[1].a == 1.2 and g.steps[2].kind == 2 and g.steps[2].a >= 1.2 and g.steps[2].a <= 1.6 + 1e-6)
	g.steps.clear()
	g.strike_t = 0.0
	g.strike_interval = 3.0
	var n0: int = g.patterns_made
	_run_for(g, 2.9)
	_check("no pattern before the interval", g.patterns_made == n0 and g.steps.is_empty())
	_run_for(g, 0.2)
	_check("a random pattern (0..3) queued at the interval, new interval 3..6, timer 0", g.patterns_made == n0 + 1 and g.last_pattern >= 0 and g.last_pattern <= 3 and g.strike_t < 0.05 and g.strike_interval >= 3.0 and g.strike_interval <= 6.0)
	# bolts: ranges
	g.steps.clear()
	for i in 200:
		g._new_step(1, 0.0, 0.2)
	g.update(DT)
	var ok := true
	var texs := {}
	for s in g.steps:
		ok = ok and s.x >= 0.0 and s.x < 3712.0 - 320.0 and s.y <= 0.0 and s.y > -633.0 - 1.0 and s.x == floorf(s.x) and s.y == floorf(s.y)
		texs[s.tex] = true
	_check("bolt: x in [0, P_w - 320), y in (-0.3 P_h, 0], both textures", ok and texs.has(2) and texs.has(3), str(texs.keys()))
	# brightest step: largest alpha, ties first
	g.steps.clear()
	g.steps.append({"sub": 1, "clock": 0.0, "a": 0.0, "b": 1.0, "kind": 0, "sil": false, "tex": 0, "x": 0.0, "y": 0.0, "alpha": 100})
	g.steps.append({"sub": 1, "clock": 0.0, "a": 0.0, "b": 1.0, "kind": 1, "sil": false, "tex": 2, "x": 5.0, "y": -5.0, "alpha": 200})
	g.steps.append({"sub": 1, "clock": 0.0, "a": 0.0, "b": 1.0, "kind": 1, "sil": false, "tex": 3, "x": 9.0, "y": -9.0, "alpha": 200})
	_check("only the brightest step is drawn (ties: the first)", g.brightest().tex == 2)
	g.steps.clear()
	# draw: no errors with queued steps
	g._new_step(0, 0.0, 0.5)
	g.update(DT)
	g.update(DT)
	await process_frame
	_check("overlay draws without error, silhouette flag follows the stage intro (off here)", g.overlay != null and not g.silhouette.visible)
	# stop(): patterns and rain stop, queued steps finish, clouds hold 3 s then fade / drift
	var g2 := _mk()
	_run_for(g2, 0.01)
	g2.steps.clear()
	g2.strike_t = 0.0
	g2.strike_interval = 3.0
	g2._new_step(2, 1.0, 0.0)
	g2.rain_logical = true
	g2.stop()
	_check("stop(): active false (once, never back on)", not g2.active)
	_run_for(g2, 0.9)
	_check("a queued step still runs after stop (clap not yet)", g2.steps.size() == 1 and g2.claps == 0)
	_run_for(g2, 0.2)
	_check("queued step finishes after stop", g2.steps.is_empty() and g2.claps == 1)
	_check("rain loop stopped when inactive", not g2.rain_logical)
	var pm: int = g2.patterns_made
	_run_for(g2, 7.0)
	_check("no new pattern after stop (8.1 s > any interval)", g2.patterns_made == pm and g2.steps.is_empty())
	# clouds: 3 s hold (15 -> 12), then fade over 12 s; per-frame 0.1 / 0.2 / 0.3 px steps
	var g3 := _mk()
	_run_for(g3, 0.01)
	g3.stop()
	_run_for(g3, 3.0)
	_check("after 3 s: cloud timer ~12, alpha ~255, scale 1.0", absf(g3.cloud_t - 11.99) < 0.02 and g3.clouds[0].alpha >= 253 and absf(g3.clouds[0].scale - 1.0) < 0.01, "t=%.3f a=%d s=%.3f" % [g3.cloud_t, g3.clouds[0].alpha, g3.clouds[0].scale])
	_run_for(g3, 6.0)
	_check("after 9 s: timer 6, alpha 127, scale 1.25", absf(g3.cloud_t - 5.99) < 0.02 and g3.clouds[0].alpha >= 125 and g3.clouds[0].alpha <= 128 and absf(g3.clouds[0].scale - 1.25) < 0.01, "t=%.3f a=%d s=%.3f" % [g3.cloud_t, g3.clouds[0].alpha, g3.clouds[0].scale])
	# x drift: 9.01 s x 60 frames x 0.1 / 0.2 / 0.3 px; cloud 2 (1216 -> 216) moves left
	_check("drift: cloud 0 right 0.1 px / frame, cloud 1 left 0.2, cloud 2 right 0.3 (9 s = 540 frames)", absf(g3.clouds[0].x - (1311.0 + 54.0)) < 1.0 and absf(g3.clouds[1].x - (1216.0 - 108.0)) < 1.5 and absf(g3.clouds[2].x - (1280.0 + 162.0)) < 2.0, "%.1f %.1f %.1f" % [g3.clouds[0].x, g3.clouds[1].x, g3.clouds[2].x])
	_check("clouds keep their y (target y unchanged)", g3.clouds[0].y == -511.0 and g3.clouds[1].y == -518.0 and g3.clouds[2].y == -438.0)
	_run_for(g3, 7.0)
	_check("after 16 s the clouds are gone (alpha 0, scale 1.5)", g3.clouds[0].alpha == 0 and absf(g3.clouds[0].scale - 1.5) < 0.001, "a=%d s=%.3f" % [g3.clouds[0].alpha, g3.clouds[0].scale])
	# the end targets: clamp at the target
	g3.clouds[1].x = 216.1
	_run_for(g3, 0.1)
	_check("a cloud clamps at its target x (216 / 2311 / 2280)", g3.clouds[1].x == 216.0)
	# release: the node frees its layer
	var lay: CanvasLayer = g3.layer
	g3.get_parent().queue_free()
	await process_frame
	await process_frame
	_check("node frees its layer / steps with the owner", not is_instance_valid(lay))
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
