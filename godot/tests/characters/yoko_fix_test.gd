# Headless test: godot --headless --path godot --script res://tests/characters/yoko_fix_test.gd
# Yoko fix list 2026-11-15: Y-F1 hit flags, HF-S1 Holy Flames sparks (ticks 18..27), TR-3 Blue Splash ice puffs, rule 9 breakable shots.
extends SceneTree
var th := TestHarness.new(self)

class Brk extends Node2D:
	var dead := false
	var got := 0
	func hurt_rect() -> Rect2:
		return Rect2(position - Vector2(10, 10), Vector2(20, 20))
	func take_player_hit(_p: float, _f: int, _from: Vector2, _k := false) -> float:
		got += 1
		return 0.0

func _fx_count(world: Node) -> int:
	return world.get_children().filter(func(c): return c is FxSprite).size()

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var f := YokoShot.new()
	f.setup_spirit(0, 1, 5.0, Vector2(100, 400))
	world.add_child(f)
	var b := YokoShot.new()
	b.setup_spirit(1, 1, 5.0, Vector2(100, 400), 4, 0)
	world.add_child(b)
	var l := YokoShot.new()
	l.setup_spirit(2, 1, 5.0, Vector2(100, 400), 2, 0)
	world.add_child(l)
	await physics_frame
	th.check_eq("Y-F1 flags", [f.get_meta("hit_flags"), b.get_meta("hit_flags"), l.get_meta("hit_flags")], [0x80000902, 0x80020282, 0x80000c02])
	# HF-P1-1: flame 0 in front of the players, flame 1 behind them
	var pl := Node2D.new()
	pl.z_index = DrawOrder.PLAYER
	world.add_child(pl)
	if f.spr.size() == 2:
		th.check_eq("HF-P1-1 flame 0 in front of the player", DrawOrder.effective_z(f.spr[0]) > DrawOrder.effective_z(pl), true)
		th.check_eq("HF-P1-1 flame 1 behind the player", DrawOrder.effective_z(f.spr[1]) < DrawOrder.effective_z(pl), true)
		th.check_eq("HF-P1-1 flame 1 in front of the enemies", DrawOrder.effective_z(f.spr[1]), DrawOrder.ENEMY_FIRE)
	var before := _fx_count(world)
	for i in 17:
		f._physics_process(1.0 / 60.0)
	th.check_eq("HF-S1 no sparks before tick 18", _fx_count(world), before)
	for i in 14:
		f._physics_process(1.0 / 60.0)
	var after := _fx_count(world)
	th.check_eq("HF-S1 sparks come in ticks 18..27 (0..2 per tick; none guaranteed, so only an upper bound)", after - before <= 20, true)
	_tr3(b, world)
	await _tr1(world)
	await _tr2()
	th.finish()

# TR-3: a puff every 6 ticks in flight (BS-P1), static frames 5..10, additive, palette row 0xf9; drift left, droop, spin, fade
func _puffs(world: Node) -> Array:
	return world.get_children().filter(func(c): return c is YokoShot.IcePuff)

func _tr3(b: YokoShot, world: Node) -> void:
	seed(1127)
	b.state = 4
	b.theta = 0.0
	var fx0 := _fx_count(world)
	var made: Array = []
	for i in 12:
		b._physics_process(1.0 / 60.0)
		for c in _puffs(world):
			if not made.has(c):
				made.append(c)
				c.set_physics_process(false)
				var off: Vector2 = c.position - (b.position + Vector2(-10.0, 0.0))
				th.check_eq("TR-3 spawn point " + str(off), absf(off.x) <= 3.001 and absf(off.y) <= 3.001, true)
	th.check_eq("TR-3 two ice puffs in 12 ticks of flight", made.size(), 2)
	th.check_eq("TR-3 no FxSprite puff", _fx_count(world), fx0)
	for c in made:
		var puff := c as YokoShot.IcePuff
		var path: String = puff.spr.texture.resource_path
		th.check_eq("TR-3 static frame " + path, range(5, 11).any(func(k): return path.ends_with("frames/%03d.png" % k)), true)
		var m := puff.spr.material as ShaderMaterial
		th.check_eq("TR-3 palette", [m.get_shader_parameter("palette_offset"), m.get_shader_parameter("shift_all")], [0xf9, true])
		th.check_eq("TR-3 additive", m.shader.resource_path.ends_with("palette_sprite_add.gdshader"), true)
		th.check_eq("TR-3 speed", puff.speed >= 40.0 and puff.speed <= 80.0, true)
		th.check_eq("TR-3 dir unit", absf(puff.dir.length() - 1.0) < 0.001, true)
		th.check_eq("TR-3 dir left", absf(wrapf(puff.dir.angle() - PI, -PI, PI)) <= 0.8001, true)
		th.check_eq("TR-3 z", [puff.z_as_relative, puff.z_index], [false, DrawOrder.layer_depth(5, 25131.072)])
		var y0 := puff.dir.y
		for k in 10:
			puff._physics_process(1.0 / 60.0)
		th.check_eq("TR-3 droop", absf(puff.dir.y - y0 - 10.0 * 0.098) < 0.0001, true)
		var ticks := 10
		while not puff.is_queued_for_deletion() and ticks < 120:
			puff._physics_process(1.0 / 60.0)
			ticks += 1
		th.check_eq("TR-3 life %d ticks" % ticks, ticks / 60.0 >= 0.51 and ticks / 60.0 <= 1.275 + 1.0 / 60.0, true)

func _near(n: String, a: Vector2, b: Vector2) -> void:
	th.check(n, a.distance_to(b) <= 0.01, "%s vs %s" % [a, b])

func _blade(world: Node, ang: float, scale_v: float) -> YokoShot:
	var s := YokoShot.new()
	s.setup_spirit(1, 1, 5.0, Vector2(100, 400), 4, 0)
	world.add_child(s)
	s.set_physics_process(false)
	s.position = Vector2(300, 200)
	var axis: Node2D = s.get_node("Axis")
	axis.rotation = -ang
	axis.scale = Vector2(scale_v, scale_v)
	return s

# TR-1: the blade turns / grows about the object point - (10, 0)
func _tr1(world: Node) -> void:
	var p := Vector2(300, 200)
	var a := _blade(world, PI, 1.0)
	var xf: Transform2D = a.blade.get_global_transform()
	_near("TR-1 180 deg, image (0, 0)", xf * Vector2.ZERO, p + Vector2(-12, 12))
	_near("TR-1 180 deg, image (48, 24)", xf * Vector2(48, 24), p + Vector2(-60, -12))
	var b := _blade(world, 0.0, 1.0)
	_near("TR-1 0 deg, image (0, 0)", b.blade.get_global_transform() * Vector2.ZERO, p + Vector2(-8, -12))
	var c := _blade(world, PI * 0.5, 0.0)
	_near("TR-1 scale 0: a point at P - (10, 0)", (c.get_node("Axis") as Node2D).global_position, p + Vector2(-10, 0))
	for s in [a, b, c]:
		s.queue_free()
	await physics_frame

# TR-2: Holy Flames sparks move, turn, grow, fade and blend additively
func _tr2() -> void:
	var w := Node2D.new()
	root.add_child(w)
	seed(1127)
	var f := YokoShot.new()
	f.setup_spirit(0, 1, 5.0, Vector2(100, 400))
	w.add_child(f)
	f.set_physics_process(false)
	var seen := {}
	var first: FxSprite = null
	for i in 28:
		f._physics_process(1.0 / 60.0)
		for c in w.get_children():
			if not (c is FxSprite) or seen.has(c):
				continue
			seen[c] = true
			var s := c as FxSprite
			s.set_physics_process(false)
			if first == null:
				first = s
			var sh: Shader = (s.material as ShaderMaterial).shader
			th.check_eq("TR-2 additive", sh.resource_path.ends_with("palette_sprite_add.gdshader"), true)
			var sc := snappedf(s.scale.x, 0.001)
			th.check_eq("TR-2 scale " + str(sc), [0.3, 0.4, 0.5, 0.6].any(func(v): return absf(v - sc) < 0.001), true)
			th.check_eq("TR-2 speed " + str(s.vel.length()), s.vel.length() >= 9.99 and s.vel.length() <= 90.01, true)
			th.check_eq("TR-2 life " + str(s.life), s.life >= 0.2549 and s.life <= 0.4251, true)
			th.check_eq("TR-2 fade", [s.fade_out, s.alpha], [true, 1.0])
			th.check_eq("TR-2 z", [s.z_as_relative, s.z_index], [false, DrawOrder.layer_depth(3, 14868.928)])
			var off: Vector2 = s.position - (f.position + Vector2(20, -35))
			th.check_eq("TR-2 spawn offset " + str(off), absf(off.y) <= 20.001 and off.x >= -30.001 and off.x <= 30.001, true)
			th.check_eq("TR-2 turned along its way", absf(angle_difference(s.rotation, -s.vel.angle())) < 0.001, true)
	th.check_eq("TR-2 sparks spawned", seen.size() > 0, true)
	if first != null:
		var from := first.position
		first.set_physics_process(true)
		for i in 27:   # 0.45 s of physics frames
			await physics_frame
		if is_instance_valid(first):
			th.check_eq("TR-2 spark gone after 0.43 s (still at " + str(from) + ")", first.is_queued_for_deletion(), true)
	w.queue_free()
	await physics_frame
