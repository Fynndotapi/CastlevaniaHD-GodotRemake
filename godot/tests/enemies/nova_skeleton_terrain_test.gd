# Headless test: godot --headless --path godot --script res://tests/enemies/nova_skeleton_terrain_test.gd   (docs/enemies/YA_SK7.md "Fix list SK7", SK7-4)
# The Nova Skeleton has the base terrain step of the exe (+0x125 = 1, gravity on): it falls off ledges, lands, and is stopped by walls.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _gap(hit: StageHit, x: int, y: int) -> int:
	for d in 600:
		if (hit.type_at(x >> 4, (y + d) >> 4) & 3) != 0:
			return d
	return -1

func _feet(e: EnemyNovaSkeleton) -> int:
	return int(e.position.y)

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	StageObjects.EMPTY_STAGES = []
	var sid := "00_04"
	var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [sid, sid])
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	p.set_process(false)
	p.set_process_input(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, sid, [p])
	var sk: Array = []
	for e in so.static_enemies:
		if e is EnemyNovaSkeleton: sk.append(e)
	_check("00_04 Nova Skeletons spawned", sk.size() >= 3, str(sk.size()))
	# (a) after 2 updates the feet are on the floor or it is falling
	for e: EnemyNovaSkeleton in sk:
		e._ensure_init()
		e._physics_process(DT)
		e._physics_process(DT)
		var g := _gap(hit, int(e.position.x), _feet(e))
		_check("(a) skeleton at %s: feet on the floor (gap %d) or falling (vy %s)" % [e.position, g, e.vel.y], g == 0 or g == 1 or e.vel.y > 0.0)
	# (b) the (3280, 879) skeleton walks off its platform and lands on a floor below
	var b: EnemyNovaSkeleton = null
	for e: EnemyNovaSkeleton in sk:
		if absf(e.position.x - 3280.0) < 40.0 and absf(e.position.y + EnemyNovaSkeleton.FEET_BELOW - 879.0) < 80.0 or (absf(e.position.x - 3280.0) < 40.0 and e.position.y < 1100.0 and b == null):
			b = e
	_check("(b) skeleton near (3280, 879) found", b != null)
	if b != null:
		var tgt := Node2D.new()
		root.add_child(tgt)
		b.target = tgt
		b.active = true
		b.failed = true
		b.state = EnemyNovaSkeleton.S_PAUSE
		var y0 := b.position.y
		for i in 360:
			tgt.position = b._pt() + Vector2(-30, 0)   # the player stays 30 px on the left: it keeps walking right
			b._physics_process(DT)
			if hit.solid(int(b.position.x), int(b.position.y) - 10):
				_check("(b) never in a solid tile", false, "t=%d %s" % [i, b.position])
				break
		var gb := _gap(hit, int(b.position.x), _feet(b))
		_check("(b) ends on a floor (gap %d), lower than its platform" % gb, gb >= 0 and gb <= 1 and b.position.y > 880.0 and b.position.y > y0, "y %s -> %s" % [y0, b.position.y])
		_check("(b) not in a tile", not hit.solid(int(b.position.x), int(b.position.y) - 10))
		tgt.queue_free()
	# (c) the (3504, 2143) skeleton walks into the nearest wall and stops there
	var c: EnemyNovaSkeleton = null
	var best := 1e9
	for e: EnemyNovaSkeleton in sk:
		var dd: float = e.position.distance_to(Vector2(3504, 2143))
		if dd < best:
			best = dd
			c = e
	_check("(c) skeleton near (3504, 2143) found", c != null and best < 80.0, str(best))
	if c != null:
		var tgt2 := Node2D.new()
		root.add_child(tgt2)
		c.target = tgt2
		c.active = true
		c.failed = true
		c.state = EnemyNovaSkeleton.S_PAUSE
		c.fall_t = 0.0
		var x := int(c.position.x)
		var wall_dir := 0
		for d in range(1, 1500):
			if hit.solid(x + d, _feet(c) - 10):
				wall_dir = 1
				break
			if hit.solid(x - d, _feet(c) - 10):
				wall_dir = -1
				break
		_check("(c) a wall found by scanning x", wall_dir != 0)
		var px_prev := -1.0
		var still := 0
		var bad := false
		for i in 1500:
			tgt2.position = c._pt() + Vector2(-30.0 * wall_dir, 0)   # walks away from the player = toward the wall
			c._physics_process(DT)
			if hit.solid(int(c.position.x), _feet(c) - 10) or hit.solid(int(c.position.x) + 4 * wall_dir, _feet(c) - 10):
				bad = true
			still = still + 1 if absf(c.position.x - px_prev) < 0.01 else 0
			px_prev = c.position.x
			if still > 30: break
		_check("(c) x stops changing at the wall (terrain.wall_hit %s, x %s)" % [c.terrain.wall_hit, c.position.x], still > 30 and c.terrain.wall_hit)
		_check("(c) no body probe inside a tile", not bad)
		tgt2.queue_free()
	# (d) the air time is reset by the cast entry and by _go_idle
	var d_e: EnemyNovaSkeleton = sk[0]
	d_e.fall_t = 0.7
	d_e._go_idle()
	_check("(d) fall_t = 0 after _go_idle", d_e.fall_t == 0.0)
	d_e.fall_t = 0.7
	d_e.state = EnemyNovaSkeleton.S_WALK
	d_e.armed = true
	d_e.failed = false
	d_e.looped = true
	d_e._s_walk(DT)
	_check("(d) fall_t = 0 after the cast entry (state %d)" % d_e.state, d_e.fall_t == 0.0 and d_e.state == EnemyNovaSkeleton.S_CAST)
	d_e.fall_t = 0.7
	d_e._on_death()
	_check("(d) fall_t = 0 after OnDeath", d_e.fall_t == 0.0)
	so.queue_free()
	p.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
