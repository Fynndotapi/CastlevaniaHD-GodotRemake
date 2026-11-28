# Headless test: godot --headless --path godot --script res://tests/enemies/dll_shot_ps_fishh_test.gd   (docs/enemies/DLL_PSfishh.md "Shots")
# DllShotPsFishh = dllshotPSfishhshot (0xb, 1): 150 px/s straight, bursts on a tile / player contact / player attack (breakable), 1 + 3 puffs, frees itself and its effects.
extends SceneTree
const DT := 1.0 / 60.0
var fails := 0
var wall_x := 1.0e9

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _solid(p: Vector2) -> bool:
	return p.x >= wall_x

func _mk(face_left: bool, at := Vector2.ZERO) -> DllShotPsFishh:
	var s := DllShotPsFishh.make(at, face_left, 20.0, RandomNumberGenerator.new())
	s.is_solid = _solid
	root.add_child(s)
	s._build()
	return s

func _step(s: Node, n: int) -> void:
	for i in n:
		if s.dead:
			return
		s._physics_process(DT)

func _fx() -> int:
	return root.get_children().filter(func(q): return q is FxSprite).size()

func _init() -> void:
	SePlayer.enabled = false
	# 1. Init: v = (dir x 150, 0), anim 4 looped, mirrored when dir >= 0 (art faces left), hit box on
	var r := _mk(false)
	var l := _mk(true)
	_check("facing flag 0: v = (150, 0), dir +1", r.vel == Vector2(150, 0) and r.dir == 1.0)
	_check("facing flag 1: v = (-150, 0), dir -1", l.vel == Vector2(-150, 0) and l.dir == -1.0)
	_check("anim a004 (fmhb anim 4)", r.spr.animation == "a004")
	_check("hit box on; dir +1 mirrors the box (frame box x 61 -> left of the point)", r.harmful and not r.hit_rects().is_empty() and r.box_local().size == Vector2(15, 8) and r.box_local().position.x < l.box_local().position.x)
	_step(r, 60)
	_check("straight, 150 px/s, no gravity", absf(r.position.x - 150.0) < 3.0 and absf(r.position.y) < 0.01, str(r.position))
	# 2. breakable (rule 9): flags bit 3, hurt_rect + take_player_hit; a hit bursts on the next update
	_check("breakable: flags bit 3, hurt_rect, take_player_hit", (r.flags & 8) != 0 and r.has_method("hurt_rect") and r.has_method("take_player_hit"))
	var fx0 := _fx()
	r.take_player_hit(5.0, 1, Vector2.ZERO)
	_check("hit: hit box off, state 1, not removed yet", not r.harmful and r.state == 1 and not r.dead and r.hit_rects().is_empty())
	_step(r, 1)
	_check("burst: 4 effect records (1 + 3), removed in the same update", r.dead and r.puffs == 4 and _fx() - fx0 == 4, "%d" % (_fx() - fx0))
	# 3. player contact bursts it too
	var c := _mk(false, Vector2(500, 0))
	c.on_player_hit()
	_step(c, 1)
	_check("player contact: burst", c.dead)
	# 4. tile contact: stops at the wall and bursts
	wall_x = 200.0
	var w := _mk(false)
	var n := 0
	while not w.dead and n < 600:
		_step(w, 1)
		n += 1
	_check("wall: burst at the wall within ~1.4 s", w.dead and n >= 75 and n <= 100 and w.position.x >= 196.0, "%d %s" % [n, w.position])
	wall_x = 1.0e9
	# 5. life 300 s: burst with no contact
	var t := _mk(false)
	t.vel = Vector2.ZERO
	t.life = 299.99
	_step(t, 2)
	_check("life > 300 s: burst", t.dead)
	# 6. effects free themselves
	for i in 400:
		await physics_frame
	var left := root.get_children().filter(func(q): return q is FxSprite).size()
	_check("no FxSprite left after 6 s", left == 0, str(left))
	# 7. owner: the fish launches it through spawn_shot; it needs no owner link (frees itself)
	var fish := EnemyDllPSfishh.new()
	var got := []
	fish.spawn_shot = func(s) -> void:
		got.append(s)
		root.add_child(s)
	_check("enemy exposes spawn_shot / shots", "spawn_shot" in fish and "shots" in fish)
	fish.free()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
