# Headless test: godot --headless --path godot --script res://tests/enemies/dll_shot_ps_ukobach_test.gd   (docs/enemies/DLL_PSukobach.md "Shots")
# DllShotPsUkobach = dllshotPSukobachfire (0, 0x37), enemy owner: a stationary flame (ukback anim 3), fades in 0.2 s, 10 s life, shrinks 0.1 per update on any contact; breakable.
extends SceneTree
const DT := 1.0 / 60.0
var fails := 0
var solid_at := Vector2(1.0e9, 1.0e9)

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _solid(p: Vector2) -> bool:
	return p.distance_to(solid_at) < 2.0

func _mk(at := Vector2.ZERO) -> DllShotPsUkobach:
	var s := DllShotPsUkobach.make(at, false, 20.0)
	s.is_solid = _solid
	root.add_child(s)
	s._build()
	return s

func _step(s: Node, n: int) -> void:
	for i in n:
		if s.dead:
			return
		s._physics_process(DT)

func _init() -> void:
	SePlayer.enabled = false
	var f := _mk(Vector2(100, 50))
	_check("anim 3 of the Ukobach OPD (frames 19..28), looped", f.spr.animation == "a003" and f.spr.sprite_frames.get_animation_loop("a003"))
	_check("stationary: no velocity, no gravity", not "vel" in f)
	_check("starts transparent, hit box on", f.spr.modulate.a == 0.0 and f.harmful and not f.hit_rects().is_empty())
	_check("box 9 x 12 about the pivot: (-4, -6, 9, 12)", f.box_local() == Rect2(-4, -6, 9, 12), str(f.box_local()))
	_step(f, 6)
	_check("fade-in 0 -> 1 over 0.2 s", f.spr.modulate.a > 0.4 and f.spr.modulate.a < 0.6, str(f.spr.modulate.a))
	_step(f, 8)
	_check("fully visible after 0.2 s", f.spr.modulate.a == 1.0)
	_step(f, 60)
	_check("does not move", f.position == Vector2(100, 50))
	_check("breakable: flags bit 3, hurt_rect, take_player_hit", (f.flags & 8) != 0 and f.has_method("hurt_rect") and f.has_method("take_player_hit"))
	# player attack: hit box off, shrink 0.1 per update: gone in 10 updates + 1
	f.take_player_hit(5.0, 1, Vector2.ZERO)
	_check("hit: hit box off, state 1", not f.harmful and f.state == 1 and f.hit_rects().is_empty())
	_step(f, 5)
	_check("shrinks 0.1 per update", absf(f.scl - 0.5) < 0.001 and absf(f.piv.scale.x - 0.5) < 0.001, str(f.scl))
	_step(f, 6)
	_check("scale reaches 0 -> state 2, then removed", f.state == 2 or f.dead, "%d" % f.state)
	_step(f, 2)
	_check("removed", f.dead)
	# life: 10 s, then the same shrink
	var l := _mk(Vector2(300, 50))
	var n := 0
	while not l.dead and n < 900:
		_step(l, 1)
		n += 1
	_check("burns 10 s, shrinks ~10 updates, removed", l.dead and absf(float(n) * DT - 10.0) < 0.5, str(n))
	# player contact (vt+0x40) and a tile under the flame put it out too
	var c := _mk(Vector2(500, 50))
	c.on_player_hit()
	_check("player contact: shrinking", c.state == 1)
	solid_at = Vector2(700, 50)
	var t := _mk(Vector2(700, 50))
	_step(t, 2)
	_check("shot point inside a tile: shrinking", t.state >= 1 and not t.harmful)
	solid_at = Vector2(1.0e9, 1.0e9)
	# the owner spawns it
	var u := EnemyDllPSukobach.new()
	_check("enemy exposes spawn_shot / shots", "spawn_shot" in u and "shots" in u)
	u.free()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
