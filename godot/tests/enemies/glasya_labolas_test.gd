# Headless test: godot --headless --path godot --script res://tests/enemies/glasya_labolas_test.gd   (docs/enemies/grasha.md, roadmap M4/01)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var target := Node2D.new()
	target.position = Vector2(900, 200)
	root.add_child(target)
	var shots := []
	var g := EnemyGlasyaLabolas.new()
	g.position = Vector2(400, 200)
	g.facing = 1
	g.on_ground = func() -> bool: return g.position.y >= 200.0
	g.spawn_shot = func(s) -> void:
		root.add_child(s)
		shots.append(s)
	root.add_child(g)
	g.setup("res://assets/enemies/grasha", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/grasha/enemy.json")), target)
	for i in 200: await physics_frame
	_check("far player: idles", g.state == EnemyGlasyaLabolas.S_IDLE and not g.seen, "state=%d" % g.state)
	target.position = g.position + Vector2(-100, 0)   # behind, in range
	var turned := false
	for i in 200:
		await physics_frame
		if g.state == EnemyGlasyaLabolas.S_TURN: turned = true
		if turned and g.state == EnemyGlasyaLabolas.S_IDLE: break
	_check("player behind -> turn and face", turned and g.facing == -1, "facing=%d" % g.facing)
	var hop := false
	var slide := false
	var bubbles := false
	var max_up := 0.0
	var hop_vx := 0.0
	var slide_vx := 0.0
	g.rng.seed = 3
	var slide_in_front := false
	for i in 6000:   # player in front (facing left): hop or breath, never the slide
		target.position = g.position + Vector2(-120, 0)
		await physics_frame
		if g.position.y > 200.0: g.position.y = 200.0
		if g.state == EnemyGlasyaLabolas.S_HOP and g.sub == 2:
			hop = true; max_up = minf(max_up, g.vel.y); if absf(g.vel.x) > absf(hop_vx): hop_vx = g.vel.x
		if g.state == EnemyGlasyaLabolas.S_SLIDE: slide_in_front = true
		for s in shots:
			if is_instance_valid(s) and s is EnemyBubble and not s.emitter: bubbles = true
		if hop and bubbles and g.state == EnemyGlasyaLabolas.S_IDLE: break
		if g.state == EnemyGlasyaLabolas.S_IDLE: g.position.x = 400.0
	_check("hop forward: (dir x 90, -120)", hop and is_equal_approx(hop_vx, -90.0) and max_up <= -100.0, "%f %f" % [hop_vx, max_up])
	_check("player in front: no slide", not slide_in_front)
	var front_act := false
	for i in 6000:   # player behind beyond the check box (x + 180): slide back only, no turn / hop / breath
		target.position = g.position + Vector2(300, 0)
		await physics_frame
		if g.position.y > 200.0: g.position.y = 200.0
		if g.state == EnemyGlasyaLabolas.S_SLIDE and g.sub == 2:
			slide = true; slide_vx = g.vel.x
		if g.state in [EnemyGlasyaLabolas.S_HOP, EnemyGlasyaLabolas.S_BREATH, EnemyGlasyaLabolas.S_TURN]: front_act = true
		if slide and g.state == EnemyGlasyaLabolas.S_IDLE: break
		if g.state == EnemyGlasyaLabolas.S_IDLE: g.position.x = 400.0
	_check("player behind, out of the box: slide back: dir x -90", slide and is_equal_approx(slide_vx, 90.0), str(slide_vx))
	_check("player behind: no hop / breath / turn", not front_act)
	# rule 9: a breath bubble is breakable (flag 8 on its hit region): a player hit pops it
	var pb := EnemyBubble.new()
	pb.state = 1
	root.add_child(pb)
	pb.position = Vector2(100, 100)
	_check("bubble has a hurt rect in flight", pb.hurt_rect().has_point(pb.position))
	pb.take_player_hit(10.0, 0x20, Vector2.ZERO)
	_check("player hit pops the bubble", pb.state != 1)
	pb.queue_free()
	_check("breath bubbles (enemy-owned)", bubbles)
	var b = shots.filter(func(s): return is_instance_valid(s) and s is EnemyBubble and not s.emitter)
	_check("bubble damage = ATK", b.is_empty() or is_equal_approx(b[0].atk, g.atk), str(g.atk))
	g.receive_hit(9999.0)
	_check("death state 8", g.state == EnemyGlasyaLabolas.S_DEAD)
	for i in 120: await physics_frame
	# death pieces: glasya_labolas_death_test.gd; here only the hand-over: body hidden after 1 s + 255 / 960 s, the enemy stays (state 9)
	_check("body faded out after 1 s + 255 / 960 s, pieces on, not removed yet", not g.spr.visible and g.state == EnemyGlasyaLabolas.S_GONE and not g.removed, "state=%d" % g.state)
	# vt+0x84 0x82316670: a hit latches seen; driver 0x823208d0 (petrified) and destructor 0x823203b8 drop the breath emitter
	var far := Node2D.new()
	far.position = Vector2(90000, 200)
	root.add_child(far)
	var h := EnemyGlasyaLabolas.new()
	h.position = Vector2(3000, 200)
	h.on_ground = func() -> bool: return h.position.y >= 200.0
	h.spawn_shot = func(s) -> void: root.add_child(s)
	root.add_child(h)
	h.setup("res://assets/enemies/grasha", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/grasha/enemy.json")), far)
	await physics_frame
	h.receive_hit(1.0)
	_check("a hit latches seen (shared vt+0x84)", h.seen and not h.removed)
	h.state = EnemyGlasyaLabolas.S_BREATH
	h.sub = 3
	await physics_frame
	var em0 = h.breath
	# one emitter for life (+0xfebc): a second breath reuses it (bubble timer / cue counter carry over); off between breaths
	h.sub = 4
	h.t = 1000.0
	await physics_frame
	var off_ok: bool = em0 != null and not em0.on and is_instance_valid(em0)
	h.state = EnemyGlasyaLabolas.S_BREATH
	h.sub = 3
	await physics_frame
	_check("breath emitter reused (one for life), off between breaths", off_ok and h.breath == em0 and em0.on)
	var em = h.breath
	var had := is_instance_valid(em)   # a freed object compares equal to null, so test validity before the frame
	h.petrified = true
	await physics_frame
	await physics_frame
	_check("petrified drops the breath emitter (driver)", had and h.breath == null and (not is_instance_valid(em) or em.dead))
	h.petrified = false
	h.state = EnemyGlasyaLabolas.S_BREATH
	h.sub = 3
	await physics_frame
	em = h.breath
	had = is_instance_valid(em)
	h.queue_free()
	await physics_frame
	await physics_frame
	_check("destructor drops the breath emitter", had and (not is_instance_valid(em) or em.dead))
	# 0x82322610: the check uses the target point +0x60 (body centre), room id at part 0 + (0, -20)
	var tps := GDScript.new()
	tps.source_code = "extends Node2D\nfunc target_point() -> Vector2: return position + Vector2(0, -30)\n"
	tps.reload()
	var tn: Node2D = tps.new()
	root.add_child(tn)
	var k := EnemyGlasyaLabolas.new()
	k.position = Vector2(5000, 200)
	var pts := []
	k.room_at = func(p: Vector2) -> int:
		pts.append(p)
		return 0
	root.add_child(k)
	k.setup("res://assets/enemies/grasha", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/grasha/enemy.json")), tn)
	tn.position = k.position + Vector2(-50, 100)   # feet 100 below (outside +80), body centre 70 below (inside)
	_check("check box by the target point (feet out, centre in)", k.player_near())
	_check("room id at part 0 + (0, -20)", pts.size() == 2 and pts[0] == k.position + Vector2(0, -20) and pts[1] == tn.position + Vector2(0, -30), str(pts))
	tn.position = k.position + Vector2(-50, -75)   # feet inside, centre 105 above (outside -100)
	_check("feet in, centre out: not seen", not k.player_near())
	# vt+0x9c 0x82322f80: frame boxes 0 and 1 both registered 0x40000009 (hurt + contact)
	await physics_frame
	await physics_frame
	var bx := k.boxes()
	_check("idle frame has 2 boxes, both hurt and contact", bx.size() == 2 and k.hurt_boxes().size() == 2 and k.contact_boxes().size() == 2, str(bx.size()))
	k.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails else 0)
