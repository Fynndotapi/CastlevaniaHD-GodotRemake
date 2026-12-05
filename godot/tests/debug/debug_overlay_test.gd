# Headless test: godot --headless --path godot --script res://tests/debug/debug_overlay_test.gd   (docs/DEBUG_MODE.md)
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	GameInput.setup()
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var player := Player.new()
	player.hit = hit
	root.add_child(player)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [player])
	var atk := SomaAttack.new()
	player.add_child(atk)
	atk.setup_default(player, so)
	player.attack = atk
	var pd := PlayerDamage.new()
	player.add_child(pd)
	pd.setup(player, so)
	player.damage = pd
	player.position = Vector2(100, 100)
	DebugOverlay._persist = false
	PerfReadout._persist = false
	var d := DebugOverlay.create(hit, so, player)
	root.add_child(d)
	await process_frame
	# M6/01: Godot turns processing on at READY for scripts with _process; the hidden overlay then collected boxes every frame (~3.3 ms)
	th.check("created off: still not processing after ready", not d.on and not d.is_processing())
	th.check("perf readout child, off by default", d.perf != null and not d.perf.on and not d.perf.visible)
	d.perf.set_on(true)
	for i in 3:
		await process_frame
	var smp := d.perf.sample()
	th.check("perf sample has frame / logic / draw / draw calls", smp.has("frame") and smp.has("logic") and smp.has("draw") and smp.has("draws"), str(smp))
	d.perf.set_on(false)
	d.set_on(false)
	th.check("off: hidden, not processing", not d.visible and not d.is_processing())
	d.set_on(true)
	await physics_frame
	await process_frame
	d.collect()
	var k := d.kinds_present()
	print("kinds ", k)
	th.check("player body box listed", k.get("hurt", 0) >= 1)
	th.check("candle / trigger boxes listed", k.get("trigger", 0) >= 1)
	th.check("zones listed", so.zones.is_empty() or k.get("zone", 0) >= 1)
	var en := so.all_enemies()
	th.check("enemy boxes listed", en.is_empty() or k.get("hurt", 0) > 1, str(en.size()))
	th.check("status text has pos/HP/room", d.status_text().contains("HP") and d.status_text().contains("room"), d.status_text())
	var npk: int = d.kinds_present().get("pickup", 0)
	var pk := Pickup.new()
	pk.position = player.position
	so.pickups.append(pk)
	d.collect()
	th.check("pickup listed", d.kinds_present().get("pickup", 0) == npk + 1)
	# a turned frame box (HitQuad, e.g. EnemyBone.hit_rects) is listed with its corners, no type error (V 2026-11-17 crash)
	var nb := d.boxes().size()
	d._add(HitQuad.new(PackedVector2Array([Vector2(0, 0), Vector2(10, 2), Vector2(8, 12), Vector2(-2, 10)])), "attack")
	d._add(HitQuad.new(PackedVector2Array([Vector2(5, 5), Vector2(5, 5), Vector2(5, 5), Vector2(5, 5)])), "attack")   # degenerate: listed, drawn as outline only
	th.check("HitQuad boxes listed with corners and bounds", d.boxes().size() == nb + 2 and d.boxes()[nb].has("pts") and d.boxes()[nb].rect == Rect2(-2, 0, 12, 12), str(d.boxes().slice(nb)))
	var nc := d.boxes().size()
	d._add(HitCircle.new(Vector2(20, 30), 6.0), "hurt")
	th.check("circle keeps its collision shape instead of drawing its bounding square", d.boxes()[nc].get("center") == Vector2(20, 30) and d.boxes()[nc].get("radius") == 6.0)
	var ev := InputEventKey.new()
	ev.keycode = KEY_F3
	ev.pressed = true
	d._unhandled_key_input(ev)
	th.check("F3 toggles off", not d.on and not d.visible and not d.is_processing())
	d._unhandled_key_input(ev)
	th.check("F3 toggles on", d.on and d.visible)
	d.queue_redraw()
	await process_frame
	th.finish()
