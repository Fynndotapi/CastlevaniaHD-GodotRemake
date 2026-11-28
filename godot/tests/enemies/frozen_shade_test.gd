# Headless test: godot --headless --path godot --script res://tests/enemies/frozen_shade_test.gd   (docs/enemies/oferia.md, roadmap M4/01)
extends SceneTree
var fails := 0
var _needle_atk := -1.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var target := Node2D.new()
	target.position = Vector2(900, 100)
	root.add_child(target)
	var shots := []
	var f := EnemyFrozenShade.new()
	f.position = Vector2(400, 100)
	f.facing = 1
	f.spawn_shot = func(s) -> void:
		root.add_child(s)
		shots.append(s)
	root.add_child(f)
	f.setup("res://assets/enemies/oferia", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/oferia/enemy.json")), target)
	var amin := 1.0
	var amax := 0.0
	var maxv := 0.0
	for i in 400:
		await physics_frame
		if i < 3: continue
		amin = minf(amin, f.spr.modulate.a); amax = maxf(amax, f.spr.modulate.a)
		maxv = maxf(maxv, f.vel.length())
	_check("hovers (state 1) with the player far", f.state == EnemyFrozenShade.S_HOVER, "state=%d" % f.state)
	_check("speed capped at 20 px/s (+ 10 % home pull) while far", maxv <= 22.05, str(maxv))
	_check("alpha shimmers within 102..204", amin >= 0.39 and amax <= 0.81 and amax - amin > 0.2, "%f..%f" % [amin, amax])
	target.position = f.position + Vector2(-80, 10)   # behind (facing right) and in the turn box
	for i in 3: await physics_frame
	_check("player behind -> turn", f.state == EnemyFrozenShade.S_TURN, "state=%d" % f.state)
	for i in 120: await physics_frame
	_check("turned to face left", f.facing == -1)
	f.rng.seed = 7
	var needle := false
	var breath := false
	var rolled := false
	for i in 4000:
		target.position = f.position + Vector2(-60, -20)   # the stand-in target is the player's body middle (+0x60); the box is around part 0 (feet - 30)
		await physics_frame
		if f.state == EnemyFrozenShade.S_NEEDLE or f.state == EnemyFrozenShade.S_BREATH: rolled = true
		for s in shots:
			if not is_instance_valid(s): continue
			if s is EnemyIceNeedle and not s.spawner: needle = true; _needle_atk = s.atk
			if s is EnemySpray.SprayParticle or s is EnemySpray: breath = true
		if needle and breath: break
		# the roll is rand(0, 5) per float loop and the frame timing varies headless: once one attack came from the roll, start the other one directly
		if rolled and f.state == EnemyFrozenShade.S_HOVER and i % 50 == 0:
			f.state = EnemyFrozenShade.S_BREATH if needle else EnemyFrozenShade.S_NEEDLE
			f.sub = 0
			f.t = 0.0
	_check("an attack rolled at a float loop end with the player in front", rolled)
	_check("ice needles (enemy-owned subclass)", needle)
	_check("breath spray", breath)
	var n = shots.filter(func(s): return is_instance_valid(s) and s is EnemyIceNeedle and not s.spawner)
	var nd := EnemyIceNeedle.new()
	root.add_child(nd)
	nd.position = Vector2(5000, 100)
	nd.state = 2
	nd.harmful = true
	_check("rule 9: an ice needle in flight has a hurt rect", nd.hurt_rect().size.x > 0.0, str(nd.hurt_rect()))
	nd.take_player_hit(10.0, 0x20, Vector2.ZERO)
	_check("rule 9: a player hit shatters the needle", nd.state == 3 and not nd.harmful)
	var nd2 := EnemyIceNeedle.new()
	root.add_child(nd2)
	nd2.position = Vector2(5000, 100)
	nd2.state = 2
	nd2.harmful = true
	nd2.on_player_hit()   # PlayerDamage calls this when the needle hurt a player
	_check("a needle that hurt a player shatters (stops being harmful, bounces back)", nd2.state == 3 and not nd2.harmful and nd2.vx != 0.0)
	# hover pull (listing 0x82341aa4..): height only; vel.x keeps the circle term (<= speed 20)
	var shade := EnemyFrozenShade.new()
	shade.position = Vector2(3000, 100)
	shade.facing = 1
	root.add_child(shade)
	shade.setup("res://assets/enemies/oferia", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/oferia/enemy.json")), target)
	var vx_max := 0.0
	var vy_sum := 0.0
	for i in 120:
		target.position = shade.position + Vector2(-150, 50)   # behind-left would turn it: keep it near but check only the first frames
		await physics_frame
		if shade.state == EnemyFrozenShade.S_HOVER:
			vx_max = maxf(vx_max, absf(shade.vel.x))
			vy_sum += shade.vel.y
	_check("hover pull: x untouched (|vx| <= 20)", vx_max <= 20.05, str(vx_max))
	_check("hover pull: y toward the player (+0.15 x (target - part 0 point))", vy_sum > 0.0, str(vy_sum))
	shade.queue_free()
	_check("needle damage = ATK", is_equal_approx(_needle_atk, f.atk), "%f vs %f" % [_needle_atk, f.atk])
	_check("layer 5: drawn in front of the players (Init part vt+0xb0(5))", f.z_index == DrawOrder.FRONT)
	# stage order: add_child (so _ready runs) first, then setup(), which resets z_index to the enemy band; Init must set layer 5 after that
	var lz := EnemyFrozenShade.new()
	lz.position = Vector2(9000, 100)
	root.add_child(lz)
	lz.setup("res://assets/enemies/oferia", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/oferia/enemy.json")), target)
	await physics_frame
	_check("layer 5 kept in the stage path (add_child, then setup)", lz.z_index == DrawOrder.FRONT, str(lz.z_index))
	lz.queue_free()
	# breath (vt+0x6c state 4 sub 2): emitter at part 0 point + (5 dir, -7) = feet + (5 dir, -37), no 1 s limit for an enemy owner, not moved after
	var b := EnemyFrozenShade.new()
	b.position = Vector2(6000, 100)
	b.facing = -1
	b.spawn_shot = func(s) -> void: root.add_child(s)
	root.add_child(b)
	b.setup("res://assets/enemies/oferia", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/oferia/enemy.json")), null)
	await physics_frame   # Init (state 0) runs on the first frame
	var sh_hit := StageHit.new()
	sh_hit.w = 1000   # open arena: an empty StageHit is all solid (type_at outside the atlas = 3) and would bend every particle
	sh_hit.h = 20
	sh_hit.data.resize(sh_hit.w * sh_hit.h * 2)
	b.hit = sh_hit
	b._breath()
	var sp: EnemySpray = b.spray
	_check("breath spray gets the stage probes for the particle wall push-out (0x8249b160)", sp.hit == sh_hit)
	_check("breath emitter at feet + (5 dir, -37)", sp.global_position.is_equal_approx(b.position + Vector2(-5, -37)), str(sp.global_position - b.position))
	_check("breath emitter has no 1 s limit (enemy owner, 0x8249a9f8)", sp.lifetime == INF)
	b.state = EnemyFrozenShade.S_BREATH
	b.sub = 3
	b.speed = 20.0
	b.recoil_dir = 1.0
	b.t = 0.0
	var p0 := sp.global_position
	for i in 90: await physics_frame
	_check("breath still on after 1.5 s and left where it was placed", is_instance_valid(sp) and not sp.dead and sp.global_position == p0)
	# kind 1 (0x8249a690): the particles are the shade's own class 0x824dc3f0 (oferia anim 5, flags 0x40000202 = ice, not breakable) and the
	# kind-1 smoke puff 0x8249ab60 comes on the first update (then every 100 frames)
	var bp: Array = sp.particles.filter(func(q): return is_instance_valid(q))
	var fp_ok: bool = not bp.is_empty() and bp.all(func(q): return q is FrozenBreathParticle and q.flags == 0x40000202 and not q.has_method("take_player_hit") and not q.has_method("hurt_rect"))
	_check("breath particles = class 0x824dc3f0 (oferia anim 5, ice 0x40000202, not breakable)", fp_ok and bp[0].spr.animation == "a005", str(bp.size()))
	# the speed is set when a particle starts; the stage push (floor / wall probes of this fixture) bends it afterwards, so read the
	# youngest started particle, not the oldest one
	var sp_v := 0.0
	var young_age := INF
	for q in bp:
		if q._state == 1 and q.age < young_age:
			young_age = q.age
			sp_v = q.vel.length()
	_check("breath particle speed 120 +- 10", sp_v >= 109.0 and sp_v <= 131.0, str(sp_v))
	_check("kind-1 smoke puff 0x8249ab60 at the first update", sp.puffs >= 1, str(sp.puffs))
	for i in 40: await physics_frame
	_check("breath stopped after 2 s", not is_instance_valid(sp) or sp.dead)
	for i in 60: await physics_frame
	_check("breath particles free themselves (fade past 60 px)", bp.all(func(q): return not is_instance_valid(q)))
	b._breath()
	sp = b.spray
	b.petrified = true
	await physics_frame
	_check("driver 0x82340728: petrified drops the emitter", b.spray == null and (not is_instance_valid(sp) or sp.dead))
	b.petrified = false
	b._breath()
	sp = b.spray
	b.queue_free()
	await physics_frame
	_check("destructor 0x82340228: the emitter goes with the shade", not is_instance_valid(sp) or sp.dead)
	# needles: spawner at part 0 point + (30 dir, 0); an enemy's needles circle the spawn point (0x824d01c8 follows player owners only)
	var nshots := []
	var c := EnemyFrozenShade.new()
	c.position = Vector2(7000, 100)
	c.facing = 1
	c.spawn_shot = func(s) -> void:
		root.add_child(s)
		nshots.append(s)
	root.add_child(c)
	c.setup("res://assets/enemies/oferia", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/oferia/enemy.json")), null)
	_check("set.dat point = exe position: the feet anchor sits 30 px below it", c.position == Vector2(7000, 130) and c._point() == Vector2(7000, 100), str(c.position))
	c._needles()
	_check("needle spawner at feet + (30 dir, -30)", nshots[0].position.is_equal_approx(c.position + Vector2(30, -30)), str(nshots[0].position - c.position))
	for i in 30: await physics_frame
	var nn = nshots.filter(func(s): return is_instance_valid(s) and s is EnemyIceNeedle and not s.spawner)
	c.position += Vector2(200, 0)
	_check("enemy needles circle the spawn point, not the moving owner", not nn.is_empty() and nn[0]._centre().is_equal_approx(Vector2(7030, 100)), str(nn[0]._centre() if not nn.is_empty() else null))
	f.receive_hit(9999.0)
	_check("death state 6", f.state == EnemyFrozenShade.S_DEAD)
	var mist_seen := 0
	var mist_ok := true
	var mv: Array = []
	var fF := 0.0
	var body_hidden := false
	for i in 100:
		await physics_frame
		if i == 50 and f.melt != null:
			mv = f.melt.verts()
			fF = f.melt.t + f.melt.k
			body_hidden = f.melt.visible and not f.spr.visible
		for m in f.mist:
			if m.spr.visible:
				mist_seen += 1
				var d: Vector2 = m.spr.position
				if d.y > 15.5 or absf(d.x) > 15.5: mist_ok = false   # spawned on the lower half circle (r 15) around the feet, then only rises
	_check("death mist (vt+0xb0): puffs shown during the melt", mist_seen > 0, str(mist_seen))
	# melt (state 6 sub 1): frame 0 as a 1 x 2 grid, quad 1 squashed upward (top by h0 x 0.01 F, bottom by 2 h0 x 0.01 F), bottom alpha 0
	var r: Rect2 = f.melt.rect
	var want_bot := r.position.y + r.size.y - r.size.y * 0.01 * fF
	var want_mid := r.position.y + r.size.y * 0.5 - r.size.y * 0.5 * 0.01 * fF
	_check("melt: body hidden, frame 0 grid, bottom edge rises 2 h0 x 0.01 F, middle h0 x 0.01 F, bottom alpha 0", body_hidden and absf(mv[0][6].y - want_bot) < 0.01 and absf(mv[0][4].y - want_mid) < 0.01 and mv[0][3].y == mv[0][4].y and mv[2][6].a == 0.0 and mv[2][4].a == 1.0 and absf(mv[1][6].y - (1.0 - 0.01 * fF)) < 0.001, "F %.1f bot %.1f want %.1f" % [fF, mv[0][6].y, want_bot])
	_check("death mist rises from the half circle under the body point + 30", mist_ok)
	for i in 10: await physics_frame
	_check("state 7 after 100 frames, the death part hidden", f.state == EnemyFrozenShade.S_GONE and not f.spr.visible and not f.melt.visible)
	for i in 600:
		if f.removed: break
		await physics_frame
	_check("removed once the last puff is out", f.removed and not f.visible and f.mist.all(func(m): return m.st == 0))
	# effects free themselves: the shade (state 7, removed) and every shot / needle / spray it spawned are gone after 20 s
	for i in 1200: await physics_frame
	var alive := nshots.filter(func(s): return is_instance_valid(s) and not s.is_queued_for_deletion())
	_check("needles / spawner of a dead shade free themselves", alive.is_empty(), str(alive.size()))
	var sp_alive := shots.filter(func(s): return is_instance_valid(s) and not s.is_queued_for_deletion() and s is EnemySpray and not s.dead)
	_check("breath emitters of removed shades are gone", sp_alive.is_empty(), str(sp_alive.size()))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
