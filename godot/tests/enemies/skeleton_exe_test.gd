# Headless test: godot --headless --path godot --script res://tests/enemies/skeleton_exe_test.gd   (docs/enemies/ya_skl.md checklist 2026-11-02)
# Wake / give-up on the 2D distance, the walk rules of 0x8236e140 (throw only nearer than the throw distance - 2 or after 2 s of walking, stop + retreat
# within 64 px, retreat window after a throw), the bone release (part 0 + (0, -22), vx = (|dx| - 20) x facing), the fall frame, and the death
# (parts, 1 s delay, skull bounce count, burst, nothing left).
extends SceneTree
var fails := 0
var cues: Array = []

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var h := StageHit.new()
	h.w = 80
	h.h = 20
	h.data.resize(80 * 20 * 2)
	for x in 80:
		for y in 20:
			h.data[(y * 80 + x) * 2 + 1] = 3 if y >= 10 else 0
	var root := Node2D.new()
	get_root().add_child(root)
	var tgt := Node2D.new()
	root.add_child(tgt)
	var s := EnemySkeleton.new()
	s.position = Vector2(400, 160)   # feet on the floor (y 160); the exe position (pivot) is 19 px above
	s.hit = h
	s.facing = 1
	s.on_ground = func() -> bool: return h.solid(int(s.position.x), int(s.position.y)) or h.solid(int(s.position.x), int(s.position.y) + 1)
	var bones := []
	s.spawn_bone = func(b: EnemyBone) -> void:
		root.add_child(b)
		bones.append(b)
	root.add_child(s)
	s.setup("res://assets/enemies/ya_skl", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/ya_skl/enemy.json")), tgt)
	var dt := 1.0 / 60.0
	var put := func(dx: float, dy: float, st: int) -> void:   # skeleton on the floor at x 400 (pivot y 141), target dx / dy from the pivot
		s.position = Vector2(400, 160)
		s.vel = Vector2.ZERO
		s.state = st
		s.walk_t = 0.0
		s.away_on = false
		s.stop_on = false
		s.facing = 1
		tgt.position = Vector2(400 + dx, 141 + dy)
	put.call(159.0, 0.0, EnemySkeleton.S_IDLE)
	s._physics_process(dt)
	_check("2D distance 159 from the pivot: wakes", s.state != EnemySkeleton.S_IDLE, str(s.state))
	put.call(160.0, 0.0, EnemySkeleton.S_IDLE)
	s._physics_process(dt)
	_check("2D distance 160: stays idle", s.state == EnemySkeleton.S_IDLE, str(s.state))
	put.call(112.0, -120.0, EnemySkeleton.S_IDLE)
	s._physics_process(dt)
	_check("dx 112 but 2D distance 164: stays idle", s.state == EnemySkeleton.S_IDLE)
	# walk: throw distance 96: |dx| 100 walks (>= 94) ...
	s.throw_dist = 96.0
	put.call(100.0, 0.0, EnemySkeleton.S_WALK)
	s._physics_process(dt)
	_check("dx 100 (>= 94): keeps walking toward the target, 45 px/s", s.state == EnemySkeleton.S_WALK and s.vel.x == 45.0 and s.facing == 1, str(s.vel))
	put.call(93.0, 0.0, EnemySkeleton.S_WALK)
	s._physics_process(dt)
	_check("dx 93 (< throw dist - 2): throws", s.state == EnemySkeleton.S_THROW, str(s.state))
	put.call(100.0, 0.0, EnemySkeleton.S_WALK)
	s.walk_t = 2.01
	s._physics_process(dt)
	_check("walked > 2 s: throws at dx 100", s.state == EnemySkeleton.S_THROW)
	var rec := []
	s.spawn_bone = func(b: EnemyBone) -> void:   # record the exe point and the target distance at the release
		root.add_child(b)
		bones.append(b)
		rec.append([s._pt(), absf(tgt.position.x - s._pt().x)])
	s.hard = true
	put.call(100.0, 0.0, EnemySkeleton.S_WALK)
	s.walk_t = 1.01
	s._physics_process(dt)
	_check("hard: walked > 1 s throws at dx 100", s.state == EnemySkeleton.S_THROW)
	s.hard = false
	var f := 0
	while bones.is_empty() and f < 200:
		s._physics_process(dt)
		f += 1
	_check("bone released at anim tick > 30", not bones.is_empty() and f >= 25 and f <= 40, "frame %d" % f)
	if not bones.is_empty():
		var b: EnemyBone = bones[0]
		_check("bone at pivot + (0, -22)", b.position == rec[0][0] + Vector2(0, -22), str(b.position))
		_check("bone vx = (|dx| - 20) x facing, vy -179.6", is_equal_approx(b.vel.x, (rec[0][1] - 20.0) * s.facing) and is_equal_approx(b.vel.y, -179.6), str(b.vel))
		_check("bone ATK = enemy ATK", b.atk == s.atk)
	s.spr.stop()   # the manual steps do not advance the sprite: the anim has ended
	f = 0
	while s.state == EnemySkeleton.S_THROW and f < 400:
		tgt.position = Vector2(s.position.x + 100.0, 141)
		s._physics_process(dt)
		f += 1
	_check("throw ends in the walk with a retreat window 0.5..1.5 s", s.state == EnemySkeleton.S_WALK and s.away_on and s.away_len >= 0.5 and s.away_len <= 1.5 and s.throw_dist >= 64.0 and s.throw_dist <= 128.0, "len %f dist %f" % [s.away_len, s.throw_dist])
	tgt.position = Vector2(s.position.x + 100.0, 141)
	s._physics_process(dt)
	_check("in the retreat window at dx 100: walks away (-45), faces the target", s.vel.x == -45.0 and s.facing == 1, str(s.vel))
	# near: |dx| <= 64 without a window: stop 2 s, velocity of that update kept (toward), then retreat
	put.call(40.0, 0.0, EnemySkeleton.S_WALK)
	s._physics_process(dt)
	_check("dx 40: stop armed (2 s), velocity toward the target kept", s.stop_on and s.away_on and s.vel.x == 45.0 and is_equal_approx(s.stop_t, 2.0), str(s.vel))
	for i in 60:
		s._physics_process(dt)
		tgt.position = Vector2(s.position.x + 40.0, 141)
	_check("1 s stopped: the walk is suspended (velocity unchanged)", s.stop_on and s.vel.x == 45.0)
	for i in 70:
		s._physics_process(dt)
		tgt.position = Vector2(s.position.x + 40.0, 141)
	_check("after 2 s: stop over, retreat (-45)", not s.stop_on and s.vel.x == -45.0, "stop_on %s vel %s" % [s.stop_on, s.vel])
	put.call(300.0, 0.0, EnemySkeleton.S_WALK)
	s._physics_process(dt)
	_check("2D distance > 256: gives up (idle, still)", s.state == EnemySkeleton.S_IDLE and s.vel == Vector2.ZERO)
	# fall frame
	s.position.y = 100.0
	s._physics_process(dt)
	_check("airborne: state 4, fall frame 22 shown", s.state == EnemySkeleton.S_FALL and s.spr.animation == "f022", s.spr.animation)
	s.position.y = 160.0
	s.vel = Vector2.ZERO
	s._physics_process(dt)
	_check("landed: idle again, anim 2", s.state == EnemySkeleton.S_IDLE and s.spr.animation == "a002", s.spr.animation)
	# death
	s.position = Vector2(400, 160)
	tgt.position = Vector2(300, 141)
	s.receive_hit(40.0)
	s.hp = 0.0
	s.kill()
	_check("death: state 5, 6 parts, body hidden", s.state == EnemySkeleton.S_DEAD and s.parts.size() == 6 and not s.spr.visible, str(s.parts.size()))
	var zero_ok := true
	for i in s.parts.size():
		if i != EnemySkeleton.SKULL:
			var sp: float = (s.parts[i][1] as Vector2).length()
			zero_ok = zero_ok and sp >= 25.0 and sp <= 50.0
	_check("no attacker knock speed (+0x1cc 0): parts at frand(25, 50) px/s (listing 0x8236dc6c)", zero_ok)
	# a marked attack: +0x1b4 = unit(region vector), +0x1cc = knock speed (0x82246df0)
	var s2 := EnemySkeleton.new()
	s2.position = Vector2(600, 160); s2.hit = s.hit; s2.on_ground = s.on_ground
	root.add_child(s2)
	s2.setup("res://assets/enemies/ya_skl", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/ya_skl/enemy.json")), tgt)
	HitCheck.mark_attack(s2, Vector2(580, 140), 200.0, Vector2(1, 0))
	s2.receive_hit(1.0)
	_check("marked hit: +0x1b4 = unit(region vector), +0x1cc = knock speed", s2._hit_dir == Vector2(1, 0) and s2._hit_power == 200.0, "%s %s" % [s2._hit_dir, s2._hit_power])
	HitCheck.mark_attack(s2, Vector2(580, 140), 0.0, Vector2.ZERO)
	s2.receive_hit(1.0)
	var vc: Vector2 = s2.hurt_boxes()[0].get_center()
	_check("no region vector: +0x1b4 = unit(victim centre - attacker centre)", s2._hit_dir.is_equal_approx((vc - Vector2(580, 140)).normalized()), str(s2._hit_dir))
	HitCheck.mark_attack(s2, Vector2(580, 140), 200.0, Vector2(1, 0))
	s2.receive_hit(1.0)
	s2.hp = 0.0
	s2.kill()
	var fly_ok := true
	for i in s2.parts.size():
		var v: Vector2 = s2.parts[i][1]
		if i == EnemySkeleton.SKULL:
			fly_ok = fly_ok and v.x == 0.0 and s2.parts[i][2] > 0.0   # skull straight up, Godot spin positive when the hit points right
		else:
			fly_ok = fly_ok and v.x > 0.0 and v.y < 0.0 and v.length() >= 100.0 - 0.01 and v.length() <= 240.0 + 0.01 and s2.parts[i][2] > 0.0
	_check("knock 200 to the right: parts fly up-right at 200 x frand(0.5, 1.2), spin clockwise", fly_ok)
	s2.free()
	var t := 0.0
	while t < 0.9:
		s._physics_process(dt)
		t += dt
	_check("within the 1 s delay: no part has faded", s.parts.all(func(p): return p[3] == 255))
	var burst := -1.0
	while not s.removed and t < 8.0:
		s._physics_process(dt)
		t += dt
		if burst < 0.0 and s.state == EnemySkeleton.S_GONE:
			burst = t
	_check("skull burst then removed", s.removed and burst > 1.0, "burst at %.2f s, removed at %.2f s" % [burst, t])
	var skull_contacts: int = s.parts[EnemySkeleton.SKULL][6] if s.parts.size() > EnemySkeleton.SKULL else -1
	_check("skull had touched the floor at least 3 times when it armed (or the 5 s clock ran)", skull_contacts >= 3 or t >= 5.0, "contacts %d" % skull_contacts)
	await process_frame
	var left := 0
	for c in root.get_children():
		if c is FxSprite and not c.is_queued_for_deletion():
			left += 1
	print("effects left right after the burst: ", left)
	s.queue_free()
	for i in 120:
		await process_frame
	var any_left := 0
	for c in root.get_children():
		if c is FxSprite or c is Sprite2D:
			any_left += 1
	_check("effects free themselves (no FxSprite / part sprite left 2 s after removal)", any_left == 0, str(any_left))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
