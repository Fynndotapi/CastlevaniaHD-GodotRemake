# Headless test: godot --headless --path godot --script res://tests/gimmicks/gear_test.gd
# gear0 / gearobj (docs/gimmicks/gearobj.md, Opus checklist run 1 fix list 1-5): one-way circle, loop SE 0xf8 for every gear0 and stopped when freed,
# type >= 11 -> type 1, gearobj types 0..25 only.
extends SceneTree
var th := TestHarness.new(self)


func _gear(so: Node, type: int, period: float) -> Node2D:
	return GimmickGear.add_to(so, {"x": 400, "y": 300, "params": [type, _be_word(period)]})

func _be_word(v: float) -> int:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_float(0, v)
	return (b[3] << 24) | (b[2] << 16) | (b[1] << 8) | b[0]

func _init() -> void:
	var so := StageObjects.new()
	root.add_child(so)
	var h := StageHit.new()
	h.w = 80
	h.h = 40
	h.data.resize(80 * 40 * 2)
	so.hit = h
	SePlayer.played.clear()
	var g0: GimmickGear = _gear(so, 0, 6.0)
	th.check("type 0: radius 48 one-way circle (not solid)", g0.radius == 48.0 and not g0.solid_kind() and g0.enabled and g0 in h.movers)
	th.check("top row of the circle: centre y - r at the centre, higher up the rim lower", g0.oneway_y(400) == 252 and g0.oneway_y(400 + 48) == 300 and g0.oneway_y(400 + 49) == -1 and g0.oneway_y(400 + 30) > 252)
	th.check("one-way floor on the top rim, none below the centre line or outside", h.oneway_floor(400, 252) and not h.oneway_floor(400, 348) and not h.oneway_floor(400 + 60, 252) and not h.solid(400, 300))
	var g1: GimmickGear = _gear(so, 1, 6.0)
	# stage-start hook (fixes 8-10): nothing runs before the intro camera ends
	var deco: GimmickGearDeco = GimmickGearDeco.add_to(so, {"x": 0, "y": 0, "params": [0, 0]})
	var has_anim := deco.sprite_frames != null
	g0.update(0.5, [])
	so._check_stage_start()
	th.check("before the stage start: no loop SE, angle 0, not turning, collider present", SePlayer.played.is_empty() and g0.loop == null and g0.angle == 0.0 and g0.enabled and not so.stage_started)
	th.check("gearobj before the stage start: first frame, not playing", not has_anim or (not deco.is_playing() and deco.frame == 0))
	var calls := [0]
	so.on_stage_start(func(): calls[0] += 1)
	var sess := StageSession.new()
	sess.hud = Hud.create([])
	so.session = sess
	so._check_stage_start()
	th.check("hud clock not started: still no hook", not so.stage_started and calls[0] == 0)
	sess.hud.timer_started = true
	so._check_stage_start()
	so._check_stage_start()
	th.check("stage start hook: called once for every registered gimmick", so.stage_started and calls[0] == 1)
	th.check("loop SE 0xf8 started at the stage start", SePlayer.cue(0xf8) != "" and SePlayer.cue(0xf8) in SePlayer.played and g0.started, SePlayer.cue(0xf8))
	th.check("gearobj plays after the stage start", not has_anim or deco.is_playing())
	th.check("non-solid type 1 (no collider) also starts the loop SE", g1.radius == 0.0 and not g1.enabled and SePlayer.played.count(SePlayer.cue(0xf8)) == 2, str(SePlayer.played.count(SePlayer.cue(0xf8))))
	g0.rate = 1.0
	g0.update(0.5, [])
	th.check("gear turns after the stage start", absf(g0.angle - 0.5) < 1e-5)
	var late: GimmickGear = _gear(so, 1, 6.0)
	th.check("a gimmick added after the stage start is started at once", late.started and SePlayer.played.count(SePlayer.cue(0xf8)) == 3)
	var g11: GimmickGear = _gear(so, 11, 6.0)
	th.check("type 11 -> the ctor default type 1 (kept, no collider)", g11 != null and g11.radius == 0.0 and not g11.enabled)
	var g99: GimmickGear = _gear(so, 99, 6.0)
	th.check("type 99 -> type 1", g99 != null and g99.radius == 0.0)
	var gl: GimmickGear = _gear(so, 10, -6.0)
	th.check("type 10: radius 104, reverse direction", gl.radius == 104.0 and gl.rate < 0.0)
	g1._exit_tree()   # Unload 0x82393380: the loop SE handle is stopped and dropped
	th.check("unload drops the loop handle", g1.loop == null)
	var deco_ok := true
	for t in [0, 3, 4, 25]:
		deco_ok = deco_ok and GimmickGearDeco.add_to(so, {"x": 0, "y": 0, "params": [t, 0]}) != null
	th.check("gearobj types 0..25 built", deco_ok)
	th.check("gearobj type 26 / 27 dropped (reads past the table / skipped)", GimmickGearDeco.add_to(so, {"x": 0, "y": 0, "params": [26, 0]}) == null and GimmickGearDeco.add_to(so, {"x": 0, "y": 0, "params": [27, 0]}) == null)
	th.check("gear z: radius types depth 20196.608 -> +3, non-radius 20000 -> +0, in front of the fg tiles, behind the candles", g0.z_index == DrawOrder.GEAR_DECO + 3 and DrawOrder.gear_z(20000.0) == DrawOrder.GEAR_DECO and DrawOrder.gear_z(20065.535) == DrawOrder.GEAR_DECO + 1 and DrawOrder.gear_z(20131.072) == DrawOrder.GEAR_DECO + 2 and g0.z_index > DrawOrder.STAGE_FG and g0.z_index < DrawOrder.BG_OBJECT)
	# fix 6 / 7: direction + tangent step
	var gp: GimmickGear = _gear(so, 0, 6.0)
	var gn: GimmickGear = _gear(so, 0, -6.0)
	var da := 0.1
	var sr := gp.rider_step(gp.position + Vector2(48, 0), da)
	th.check("rider at the right moves up by radius x da (positive rate = counter-clockwise)", absf(sr.x) < 1e-4 and absf(sr.y - (-4.8)) < 1e-4, str(sr))
	var st := gp.rider_step(gp.position + Vector2(0, -48), da)
	th.check("rider at the top moves left", absf(st.x - (-4.8)) < 1e-4 and absf(st.y) < 1e-4, str(st))
	th.check("negative rate reverses the step", gn.rider_step(gn.position + Vector2(48, 0), -da).y > 0.0)
	th.check("|da| < 1e-5 -> no step", gp.rider_step(gp.position + Vector2(48, 0), 1e-6) == Vector2.ZERO)
	th.check("step length independent of the rider distance", absf(gp.rider_step(gp.position + Vector2(10, 0), da).length() - 4.8) < 1e-4)
	gp.rate = 1.0
	gp.update(0.5, [])
	th.check("sprite rotation = -angle for a positive rate (counter-clockwise)", gp.spr == null or absf(gp.spr.rotation + 0.5) < 1e-5)
	th.finish()
