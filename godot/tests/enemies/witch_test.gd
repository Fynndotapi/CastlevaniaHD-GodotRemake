# Headless test: godot --headless --path godot --script res://tests/enemies/witch_test.gd   (docs/enemies/majo.md, roadmap M4/03)
extends SceneTree
var fails := 0
var _check_once_floor := false
const DIR := "res://assets/enemies/majo"

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _make(tgt: Node2D, pos: Vector2) -> EnemyWitch:
	var e := EnemyWitch.new()
	e.position = pos
	e.facing = 1
	e.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0
	e.on_se = func(_id: int, _p: Vector2) -> void: pass
	e.spawn_shot = func(s) -> void: root.add_child(s)
	root.add_child(e)
	e.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), tgt)
	return e

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	target.position = Vector2(5000, 300)
	root.add_child(target)
	var e := EnemyWitch.new()
	e.position = Vector2(1000, 200)
	e.facing = -1
	e.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0
	e.on_se = func(_id: int, _p: Vector2) -> void: pass
	var shots: Array = []
	e.spawn_shot = func(s) -> void:
		shots.append(s)
		root.add_child(s)
	root.add_child(e)
	e.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), target)
	await physics_frame
	await physics_frame
	_check("HP from row 26 (23)", e.max_hp >= 23.0, str(e.max_hp))
	for i in 180: await physics_frame
	_check("player far: idles in place", e.state == EnemyWitch.S_IDLE and e.position == Vector2(1000, 200))
	# broom sparkles (0x822e9a10): one per 0.1 s behind her (facing left: x + 16..24, y - 16..-4), each frees itself within 0.6 s
	var sp: Array = shots.filter(func(x): return is_instance_valid(x) and x is EnemyWitchSparkle)
	_check("sparkle once the 0.1 s clock is passed (> 0.1: every 7th frame at 60 fps)", e.sparkles >= 24 and e.sparkles <= 27, str(e.sparkles))
	var live: Array = sp.filter(func(x): return is_instance_valid(x))
	_check("sparkles free themselves (life 0.2..0.6 s)", live.size() >= 1 and live.size() <= 7, str(live.size()))
	var behind := true
	for x in live:
		var d: Vector2 = x.position - e.position
		if d.x < 15.0 or d.x > 25.0 or d.y < -16.5 or d.y > -3.5: behind = false
	_check("sparkles behind her (facing left: right side, 4..16 px up)", behind)
	# player within 320: flies beside them, sometimes casts the orb
	target.position = Vector2(1200, 280)
	var moved := false
	var first_facing := 0
	var max_v := 0.0
	for i in 2400:
		await physics_frame
		if (e.state == EnemyWitch.S_MOVE or e.state == EnemyWitch.S_CAST) and not moved:
			moved = true
			first_facing = e.facing   # picked at the left of the player: faces right (not the goal side)
		max_v = maxf(max_v, e.vel.length())
		if e.casts >= 1 and e.state == EnemyWitch.S_IDLE: break
	_check("aware: flies toward the player (speed <= 120)", moved and max_v > 79.0 and max_v <= 120.01, str(max_v))
	_check("faces the player's side (left of the player: faces right)", first_facing == 1, str(first_facing))
	_check("casts an Energy Flow orb", e.casts >= 1 and shots.any(func(s): return is_instance_valid(s) and s is EnemyEnergyFlow), str(e.casts))
	_check("ends near the player (within 130 px: the goal is up to 60 px beside, 48 above)", e.position.distance_to(target.position) < 130.0, str(e.position))
	var orb: EnemyEnergyFlow = null
	for s in shots:
		if is_instance_valid(s) and s is EnemyEnergyFlow: orb = s
	_check("orb hurts players: harmful, atk = witch ATK", orb != null and (orb.dead or orb.harmful) and orb.atk == e.atk)
	_check("cast cue", e.sounds.has("VX_MAJO_TAME"))
	# hurt: wants a heal; heal zone on the floor below heals a hurt enemy inside it
	e.hp = 5.0
	e._on_hit_alive()
	var healed := false
	for i in 1200:
		await physics_frame
		if e.heals == 0 and not e.want_heal: e._on_hit_alive()   # rand(-10, 10) excludes 10: < 1 drops the wish (11 / 20)
		if e.heals >= 1 and e.hp > 5.0: healed = true; break
	_check("after a hit: drops a Heal zone on the floor and is healed (+30 placeholder)", healed, "%f heals %d" % [e.hp, e.heals])
	_check("layer 5: drawn in front of the players (Init part vt+0xb0(5))", e.z_index == DrawOrder.FRONT, str(e.z_index))
	# death 0x822e9158: falls to the floor, slides along it at 80 px/s in her facing with SE 0xaf every 0.5..1 s, a wall 8 px ahead -> state 5
	e.facing = 1
	var wall_x := e.position.x + 200.0
	e.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0 or q.x >= wall_x
	e.kill()
	var gone := false
	var landed_x := 0.0
	var slide_v := 0.0
	var frames := 0
	for i in 900:
		await physics_frame
		frames += 1
		if e.state == EnemyWitch.S_DEATH and e.sub == 1:
			if landed_x == 0.0: landed_x = e.position.x
			slide_v = maxf(slide_v, e.vel.x)
			_check_once_floor = absf(e.position.y - 300.0) < 1.0
		if e.removed: gone = true; break
	_check("death: VX_MAJO_OUT + SE 0x7c on entry", e.sounds.has("VX_MAJO_OUT") and e.sounds.has(0x7c))
	_check("death: lands, slides forward at 80 px/s on the floor", landed_x > 0.0 and is_equal_approx(slide_v, 80.0) and _check_once_floor, "%f %f" % [slide_v, e.position.y])
	_check("death slide: SE 0xaf", e.sounds.has(0xaf))
	var n_sp := e.sparkles
	_check("death: the wall 8 px ahead ends it (SE 0x7c again, removed)", gone and e.sounds.count(0x7c) == 2 and e.position.x >= wall_x - 9.0 and e.position.x < wall_x, "%s %d" % [str(e.position), e.sounds.count(0x7c)])
	_check("no sparkles in the death anim", e.sparkles == n_sp)
	# no wall: the 10 s death clock ends it
	var w := _make(target, Vector2(3000, 200))
	await physics_frame
	w.kill()
	var n := 0
	while not w.removed and n < 1000:
		await physics_frame
		n += 1
	_check("death: 10 s clock ends an endless slide", w.removed and n > 560 and n < 640, str(n))
	# target point: the aware check and the goal use +0x60 (the body centre), not the feet
	var tps := GDScript.new()
	tps.source_code = "extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -30)
"
	tps.reload()
	var tn: Node2D = tps.new()
	root.add_child(tn)
	var a := _make(tn, Vector2(6000, 200))
	await physics_frame
	tn.position = Vector2(6000, 200 - 300)   # feet 300 px away (inside 320), body centre 330 px (outside)
	a._update_aware()
	_check("aware by the target point: body centre 330 px away -> not aware", not a.aware)
	tn.position = Vector2(6100, 200 + 315)   # feet 335 px away, body centre within 320
	a._update_aware()
	_check("aware by the target point: body centre in range -> aware", a.aware)
	a._enter(EnemyWitch.S_MOVE)
	var gy: float = tn.position.y - 30.0 - a.goal.y
	_check("goal 12..48 px above the target point (not the feet)", gy >= 12.0 and gy <= 48.0, str(gy))
	# stage path: add_child first (_ready), then setup (resets z_index), Init after: layer 5 kept
	var z := _make(target, Vector2(7000, 200))
	await physics_frame
	_check("layer 5 kept in the stage path (add_child, then setup)", z.z_index == DrawOrder.FRONT, str(z.z_index))
	# heal zone lift (0x823c2d80): floor tile row 20 (y 320..335, floor bit 1); probes at y 200 + 7k; the first inside the tile is y 326 (row 6): lift -7 -> zone y 326 + 7 - 7
	var sh := StageHit.new()
	sh.w = 100
	sh.h = 40
	sh.data.resize(100 * 40 * 2)
	for tx in 100:
		sh.set_type(tx, 20, 1)
	var hw := _make(target, Vector2(100, 200))
	hw.hit = sh
	hw.sub = 0
	var before := root.get_child_count()
	hw._heal(0.0)
	var hz: CharlotteHeal = null
	for c in root.get_children():
		if c is CharlotteHeal: hz = c
	_check("heal zone lifted to the floor surface (probe row + 7 + lift)", hz != null and hz.position == Vector2(100, 326), str(hz.position if hz else null))
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
