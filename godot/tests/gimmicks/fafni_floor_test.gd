# Headless test: godot --headless --path godot --script res://tests/gimmicks/fafni_floor_test.gd   (docs/roadmap/M1/60)
extends SceneTree
var th := TestHarness.new(self)


func _row_clear(hit: StageHit, f: GimmickFafniFloor) -> bool:
	for tx in range(f.tx0, f.tx1):
		if hit.solid(tx * 16 + 8, f.ty * 16 + 8):
			return false
	return true

func _row_solid(hit: StageHit, f: GimmickFafniFloor) -> bool:
	for tx in range(f.tx0, f.tx1):
		if not hit.solid(tx * 16 + 8, f.ty * 16 + 8):
			return false
	return true

func _mean_piece_offset(f: GimmickFafniFloor) -> Vector2:
	var s := Vector2.ZERO
	for p in f.pieces:
		s += p.node.position
	return s / f.pieces.size()

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [])
	var fl: Array = []
	for i in [74, 75, 76, 77, 78]:
		fl.append(so.nodes_by_index.get(i))
	var want_y := [368, 816, 1200, 1584, 1776]
	var ok := true
	for i in 5:
		ok = ok and fl[i] is GimmickFafniFloor and int(fl[i].position.x) == 3088 and int(fl[i].position.y) == want_y[i]
	th.check("5 placed floors snapped to 3088 / 368, 816, 1200, 1584, 1776", ok)

	var f0: GimmickFafniFloor = fl[0]
	var f1: GimmickFafniFloor = fl[1]
	var f2: GimmickFafniFloor = fl[2]
	var widths := []
	for f in fl:
		widths.append((f.tx1 - f.tx0) * 16)
	var wok := true
	for w in widths:
		wok = wok and w >= 448 and w <= 512
	th.check("floor width 448..512 px (wall scan)", wok, str(widths))

	th.check("intact: row is solid and the box collider is active", _row_solid(hit, f0) and f0.active() and so.movers.has(f0))
	th.check("intact: frame is drawn whole", f0.spr.visible and f0.state == 0)

	# Cracked from above (byte 0): collision cleared, 11 pieces, pieces fall
	f0.message(0, Vector2(3200, 364))
	th.check("byte 0 breaks: state 2, row cleared, collider off", f0.state == 2 and _row_clear(hit, f0) and not f0.active())
	th.check("broken: frame hidden, 11 debris pieces", not f0.spr.visible and f0.pieces.size() == 11)
	f0.message(1, Vector2(3200, 364))
	th.check("second message ignored once broken", f0.state == 2 and f0.pieces.size() == 11)
	var y_before := _mean_piece_offset(f0).y
	for i in 90:   # pop (wait 0.1..0.6 s), then the fall a t^2
		await physics_frame
	th.check("cracked pieces fall (y increases)", _mean_piece_offset(f0).y > y_before, "%f -> %f" % [y_before, _mean_piece_offset(f0).y])

	# cracked setup (0x823b3e80): delay |P - I| x 0.002 + rand(0, 0.25), vy0 60..90, spin 0.1..0.2 (negative left of the impact)
	var im0 := Vector2(3200, 364)
	var okc := true
	for k in f0.pieces.size():
		var pp: Dictionary = f0.pieces[k]
		okc = okc and pp.mode == 2 and pp.a >= 0.0 and pp.a <= 0.001
	th.check("cracked pieces: mode 2, spin decay a in 0..0.001", okc)
	var f0b := GimmickFafniFloor.add_to(so, {"x": 3200, "y": 560, "params": []})
	f0b.message(0, Vector2(f0b.position.x + 100, f0b.position.y))
	var sgn_ok := true
	var delay_ok := true
	var vy_ok := true
	for k in f0b.pieces.size():
		var pp2: Dictionary = f0b.pieces[k]
		var pxk := f0b.position.x + float(GimmickFafniFloor.PARTS[k][0])
		sgn_ok = sgn_ok and ((pp2.spin < 0.0) == (pxk - (f0b.position.x + 100) < 0.0)) and absf(pp2.spin) >= 0.1 and absf(pp2.spin) <= 0.2
		var dd := absf(pxk - (f0b.position.x + 100))
		delay_ok = delay_ok and pp2.wait >= dd * 0.002 - 1e-6 and pp2.wait <= dd * 0.002 + 0.25 + 1e-6
		vy_ok = vy_ok and pp2.vel.x == 0.0 and pp2.vel.y >= 60.0 and pp2.vel.y <= 90.0
	th.check("cracked: delay = distance x 0.002 + rand(0, 0.25), vy0 60..90 down, spin 0.1..0.2 rad/tick, negative left of the impact", sgn_ok and delay_ok and vy_ok)
	var pk: Dictionary = f0b.pieces[0]
	pk.wait = 0.0
	pk.spin = 0.0
	pk.a = 0.0
	var y0: float = pk.node.position.y
	var vy0: float = pk.vel.y
	f0b.step(1.0 / 60.0)
	th.check("fall step: position += v dt, vy += t x 9.8 per tick, 2 dust on the first active frame", absf(pk.node.position.y - (y0 + vy0 / 60.0)) < 1e-4 and absf(pk.vel.y - (vy0 + (1.0 / 60.0) * 9.8)) < 1e-4 and f0b.dust_n == 2, "%f %d" % [pk.vel.y - vy0, f0b.dust_n])
	f0b.step(1.0 / 60.0)
	th.check("dust only once per piece", f0b.dust_n == 2)
	var dl: FxSprite = f0b.dust_last
	th.check("fix 5: dust = p_com00 anim 0x21 once, brown, gravity 128, scale 1..2 -> 2..3 over the anim, rotation +-pi/10, fade, layer 5", dl != null and dl.animation == "a033" and dl.accel == Vector2(0, 128) and dl.scale.x >= 1.0 and dl.scale.x <= 2.0 and dl.grow > 0.0 and dl.scale.x + dl.grow * dl.life >= 2.0 - 1e-4 and dl.scale.x + dl.grow * dl.life <= 3.0 + 1e-4 and absf(dl.spin * dl.life) <= PI / 10.0 + 1e-6 and dl.fade_out and absf(dl.modulate.r - 0x99 / 255.0) < 0.01 and dl.vel.x >= -120.0 and dl.vel.x <= 120.0 and dl.vel.y <= -30.0 and dl.vel.y >= -120.0 and dl.z_index == DrawOrder.FRONT, str(dl.animation if dl else null))
	pk.spin = 0.1
	pk.a = 100.0
	pk.ts = 0.0
	pk.spin_done = false
	for i in 20:
		f0b.step(1.0 / 60.0)
	th.check("spin decays by a x ts^2 and stops at 0", pk.spin_done and pk.spin == 0.0)
	th.check("draw: floor z = layer 3 depth 20000; piece 0 drawn last (nearest) of the pieces", f0b.z_index == DrawOrder.layer_depth(3, 20000.0) and f0b.pieces[0].node.get_index() > f0b.pieces[1].node.get_index() and f0b.pieces[1].node.get_index() > f0b.pieces[10].node.get_index())

	# Stomped (byte 1): a static tilted pose (0x823b4360)
	var impact := f1.position + Vector2(200, 8)
	f1.message(1, impact)
	var tiles_clear := true
	for tx in range(f1.tx0, f1.tx1):
		tiles_clear = tiles_clear and hit.type_at(tx, f1.ty) == 0
	th.check("byte 1 breaks: state 3, row tiles cleared (the quad colliders carry the notch)", f1.state == 3 and tiles_clear)
	var l1 := (impact - f1.position).length()
	var l2 := (impact - (f1.position + Vector2(504, 0))).length()
	var pose_ok := true
	for k in f1.pieces.size():
		var pc: Dictionary = f1.pieces[k]
		var dpx := (f1.position + Vector2(GimmickFafniFloor.PARTS[k][0], 0)) - impact
		var n: Sprite2D = pc.node
		var base := atan(16.0 / l2) if dpx.x >= 0.0 else -atan(16.0 / l1)
		var lift := dpx.length() * 16.0 / (l2 if dpx.x >= 0.0 else l1)
		pose_ok = pose_ok and absf(n.rotation - base) <= PI / 8.0 + 1e-4 and absf(n.position.y - (8.0 - lift)) < 1e-3 and pc.mode == 3
	th.check("stomp pose: angle +theta2 (right) / -theta1 (left) +- 22.5 deg, y lifted by |d| x 16 / L, mode 3", pose_ok)
	th.check("4 dust per piece (44)", f1.dust_n == 44, str(f1.dust_n))
	var rot_before: float = f1.pieces[3].node.rotation
	var pos_before: Vector2 = f1.pieces[3].node.position
	for i in 6:
		f1.step(0.05)
	th.check("stomped pieces are static after the setup", f1.pieces[3].node.rotation == rot_before and f1.pieces[3].node.position == pos_before)
	th.check("stomped: two quad colliders in the mover lists, covering the row ends around the impact", f1.quads.size() == 2 and so.movers.has(f1.quads[0]) and hit.movers.has(f1.quads[1]) and f1.quads[0].rect().end.x >= impact.x + 15.0 and f1.quads[1].rect().position.x <= impact.x - 15.0 and f1.quads[0].active())
	var qa: Variant = f1.quads[0]
	var qb: Variant = f1.quads[1]
	var lx: float = f1.position.x - 1.0
	th.check("G-Q1 quad A top height: y at L, I.y + 16 at I.x + 16", absf(qa.top_y(lx) - f1.position.y) < 0.01 and absf(qa.top_y(impact.x + 16.0) - (impact.y + 16.0)) < 0.01, str(qa.pts))
	th.check("G-Q1 quad B top height: I.y + 16 at I.x - 16, y at the right end", absf(qb.top_y(impact.x - 16.0) - (impact.y + 16.0)) < 0.01 and absf(qb.pts[1].y - f1.position.y) < 0.01 and absf(qb.pts[1].x - (lx + float((f1.tx1 - f1.tx0) * 16))) < 0.01, str(qb.pts))
	th.check("G-Q1 bottom corners: L + (0, 16), I + (16, 32); I + (-16, 32), L + (W, 16)", qa.pts[3].is_equal_approx(Vector2(lx, f1.position.y + 16.0)) and qa.pts[2].is_equal_approx(impact + Vector2(16, 32)) and qb.pts[3].is_equal_approx(impact + Vector2(-16, 32)) and absf(qb.pts[2].y - (f1.position.y + 16.0)) < 0.01)
	f1.message(1, impact)
	th.check("stomped: a second stomp does nothing", f1.state == 3 and f1.quads.size() == 2)
	var q0: Node = f1.quads[0]
	f1.message(0, impact)
	th.check("stomped + byte 0 -> cracked: quads removed from the lists, pieces switch to the fall", f1.state == 2 and f1.quads.is_empty() and not so.movers.has(q0) and not hit.movers.has(q0) and f1.pieces[0].mode == 2)
	f1.message(1, impact)
	th.check("cracked ignores later messages", f1.state == 2)

	# fix 6: dust spin = a rate; the angle += rate x age every frame
	f1._dust(Vector2.ZERO, 1)
	var du: FxSprite = f1.dust_last
	du.set_physics_process(false)
	th.check("dust spin: rate within +-pi/10, accumulating", du.spin_accumulates and absf(du.spin) <= PI / 10.0)
	du.spin = 0.3
	du.life = 10.0
	du.rotation = 0.0
	for i in 36: du._physics_process(1.0 / 60.0)
	th.check("dust spin: rate 0.3, 36 frames -> 3.33 rad", absf(absf(du.rotation) - 3.33) < 0.01, str(du.rotation))
	du.queue_free()

	# Untouched floor stays solid
	th.check("untouched floor stays solid", _row_solid(hit, f2) and f2.active() and f2.state == 0)
	th.finish()
