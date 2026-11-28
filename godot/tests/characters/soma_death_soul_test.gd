# Headless test: godot --headless --path godot --script res://tests/characters/soma_death_soul_test.gd   (docs/attacks/soul/death.md DS-1..4)
# Death soul (RB guardian): holder timing (first scythe 1.0 s, then (8 - type) x 0.15 + 0.8 s), spawn point, homing / speed of the scythe, Survival target,
# release ends only the holder, struck only by other players in Survival.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

class PlayerStub extends Node2D:
	var mp := 1000.0
	var facing := 1
	var dead := false
	func mp_available() -> float:
		return mp
	func spend_mp(c: float) -> void:
		mp -= c
	func target_point() -> Vector2:
		return position + Vector2(0, -20)

class Dummy extends Node2D:
	var hp := 100000.0
	var removed := false
	var got: Array = []
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-8, -40), Vector2(16, 40))]
	func receive_hit(power: float, _flags := 0) -> float:
		got.append(power)
		return power

func _step_scythes(g: SomaGuardian, dt: float) -> void:
	for b in g.bats:
		if is_instance_valid(b) and b is CharlotteDeathscythe:
			b.step(dt)

func _run_until_made(g: SomaGuardian, h: SomaSoulDeath, n: int, max_s: float) -> float:
	var dt := 1.0 / 60.0
	var t := 0.0
	while h.made < n and t < max_s:
		g.frame(dt, false)
		_step_scythes(g, dt)
		t += dt
	return t

func _init() -> void:
	var dt := 1.0 / 60.0
	var p := PlayerStub.new()
	p.position = Vector2(500, 400)
	var world := Node2D.new()
	root.add_child(world)
	world.add_child(p)
	await process_frame
	var souls := SomaSouls.new()
	souls.absorbed[15] = 1
	_check("Death equips in RB and is built", souls.equip_guardian(15) and SomaGuardian.is_built(15))
	_check("interval level 1 = 2.0 s, level 9 = 0.8 s", absf(SomaSoulDeath.interval(0) - 2.0) < 1e-4 and absf(SomaSoulDeath.interval(8) - 0.8) < 1e-4)
	var foe := Dummy.new()
	foe.position = Vector2(700, 400)
	world.add_child(foe)
	var g := SomaGuardian.new()
	root.add_child(g)
	g.setup(p, world, souls)
	g.enemies = [foe]
	g.frame(dt, true)
	var h: SomaSoulDeath = g.bats[0]
	_check("press starts the holder", g.active and h is SomaSoulDeath)
	var hr: Array = h.hit_rects()
	_check("SO-P5-6 holder: a sprite in the world and one 13 x 26 hit rect at the stage origin", h.spr0 != null and h.spr0.get_parent() == world and hr.size() == 1 and absf(hr[0].size.x - 13.0) < 0.01 and absf(hr[0].size.y - 26.0) < 0.01 and absf(hr[0].get_center().x) < 20.0 and absf(hr[0].get_center().y) < 60.0 and h.get_meta("hit_flags") == 0x80000022, str(hr))
	var spr_ref: Sprite2D = h.spr0
	var t1 := _run_until_made(g, h, 1, 5.0)
	_check("first scythe ~1.0 s after the summon", absf(t1 - 1.0) < 0.05, str(t1))
	var s: CharlotteDeathscythe = g.bats[1]
	var rel := s.position - p.target_point()
	_check("spawn within +-(16..30) x, 0..30 above the body", absf(rel.x) >= 15.9 and absf(rel.x) <= 30.1 and rel.y <= 0.1 and rel.y >= -30.1, str(rel))
	_check("scythe is variant 1 with the soul damage", s.variant == 1 and s.power > 0.0)
	var t2 := _run_until_made(g, h, 2, 5.0)
	_check("then one every 2.0 s (level 1)", absf(t2 - 2.0) < 0.05, str(t2))
	# scythe: appear -> spin 1 s -> homing for 3 s toward the target, speed 48 / s up to 96
	var s2: CharlotteDeathscythe = g.bats[2]
	for i in 600:
		if s2.state == 2:
			break
		s2.step(dt)
	_check("scythe reaches the home state", s2.state == 2, str(s2.state))
	_check("no motion in the spin (speed 0)", s2.vel == Vector2.ZERO)
	s2.position = Vector2(500, 300)
	s2.heading = Vector2.LEFT   # 180 deg off the target to the right-below
	var h0 := s2.heading
	for i in 30:
		s2.step(dt)
	_check("heading turns toward the target", s2.heading.dot((foe.position + Vector2(0, -20) - s2.position).normalized()) > h0.dot((foe.position + Vector2(0, -20) - Vector2(500, 300)).normalized()))
	_check("speed accelerates 48 / s", absf(s2.speed - 48.0 * 0.5) < 2.0, str(s2.speed))
	for i in 120:
		s2.step(dt)
	_check("speed capped at 96", absf(s2.speed - 96.0) < 0.001, str(s2.speed))
	# a scythe over the dummy hits it through the guardian walk
	var n0 := foe.got.size()
	s2.position = foe.position + Vector2(0, -20)
	g.frame(dt, false)
	_check("scythe hits an enemy (soul power)", foe.got.size() > n0 and absf(foe.got[-1] - s2.power) < 0.001)
	# release: the holder ends, scythes live on
	g.frame(dt, true)
	_check("SO-P5-6 the holder's sprite and region go with it", not is_instance_valid(spr_ref) or spr_ref.is_queued_for_deletion() and h.hit_rects().is_empty())
	_check("RB again releases the holder only", not g.active and h.dead and not s2.dead and not g.bats.is_empty())
	# Survival: target = the nearest other player; breakable only by other players
	var other := PlayerStub.new()
	other.position = Vector2(800, 400)
	world.add_child(other)
	var h2 := SomaSoulDeath.new()
	h2.setup_holder(1, 1, 5.0)
	h2.owner_point = func(): return p.target_point()
	h2.player_targets = func(): return [other]
	h2.targets = func(): return [foe]
	h2.owner_node = p
	h2.world = world
	var got: Array = []
	h2.on_scythe = func(sc): got.append(sc)
	h2._throw()
	var sc: CharlotteDeathscythe = got[0]
	var tp: Variant = sc.target_pt.call()
	_check("Survival: target = the other player", tp != null and (tp as Vector2).is_equal_approx(other.target_point()), str(tp))
	sc.state = 2
	EnemyBone.survival = false
	_check("not breakable outside Survival", not sc.struck_by_player(other))
	EnemyBone.survival = true
	_check("own attacks do not break it", not sc.struck_by_player(p))
	_check("another player's attack breaks it in Survival", sc.struck_by_player(other) and sc.state == 4)
	EnemyBone.survival = false
	# SO-P5-1: homing turn is toward the target
	var hs := CharlotteDeathscythe.new()
	hs.variant = 1
	hs.heading = Vector2(1, 0)
	hs.target_pt = func(): return Vector2(0, 100)
	hs._home(dt)
	_check("SO-P5-1 homing turns toward the target", hs.heading.y > 0.0 and absf(hs.heading.angle() - PI / 2.0 / 60.0) < 1e-4, str(hs.heading.angle()))
	hs.free()
	print("soma_death_soul_test: ", "OK" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails else 0)
