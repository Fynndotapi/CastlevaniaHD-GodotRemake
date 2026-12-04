# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/enemies/walker_wall_test.gd
# V 2026-10-24: Axe Knights / Skeletons walked into walls (only zombies had the wall stop). A walker chasing a target behind a wall
# must stop at the wall (BT-2: the exe wall probes through EnemyBase.exe_terrain; classes still on land_sweep -> EnemyBase._step_x).
extends SceneTree
var th := TestHarness.new(self)

func _map() -> StageHit:   # floor row at y 320, a wall column at x 400..415 from y 240 to the floor
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((320 >> 4) * h.w + tx) * 2 + 1] = 3
	for ty in range(240 >> 4, 320 >> 4):
		h.data[(ty * h.w + (400 >> 4)) * 2 + 1] = 3
	return h

func _walker(k: EnemyBase, h: StageHit, target: Node2D, dir: String) -> void:
	k.position = Vector2(300, 320)
	k.facing = 1
	k.hit = h
	if "on_ground" in k:   # classes not yet on EnemyBase.exe_terrain (BT-2) keep the stage stand-in
		k.on_ground = func() -> bool: return BodyProbe.on_floor(h.point, k.position)
		k.land_sweep = true
	k.spawn_bone = func(b) -> void: b.queue_free()
	root.add_child(k)
	k.setup(dir, JSON.parse_string(FileAccess.get_file_as_string(dir + "/enemy.json")), target)

func _init() -> void:
	var h := _map()
	var target := Node2D.new()
	target.position = Vector2(520, 320)   # behind the wall
	root.add_child(target)
	var k := EnemyAxeKnight.new()
	_walker(k, h, target, "res://assets/enemies/axe_am")
	var max_x := 0.0
	for i in 900:
		await physics_frame
		max_x = maxf(max_x, k.position.x)
		if k.state == EnemyAxeKnight.S_CHARGE and k.sub == 2: k.at = 0.0   # keep charging into the wall
	th.check("axe knight stops at the wall (exe wall probes: body never past x 400 - 8)", max_x <= 400.0 - 8.0 + 0.01 and not h.solid(int(k.position.x) + 8, int(k.position.y) - 24), "max x %.1f" % max_x)
	var s := EnemySkeleton.new()
	_walker(s, h, target, "res://assets/enemies/ya_skl")
	s.position.x = 360.0   # inside the 160 px wake distance of the target, 40 px from the wall
	target.position = Vector2(470, 320)
	max_x = 0.0
	for i in 900:
		await physics_frame
		s.throw_dist = 4.0   # keep walking toward the target (no throw / retreat)
		max_x = maxf(max_x, s.position.x)
	th.check("skeleton walks up to the wall and stops (exe wall probes)", max_x <= 400.0 - 4.0 + 0.01 and max_x > 385.0, "max x %.1f" % max_x)
	# Minotaur: thrust / leap used to carry it into walls (V 2026-10-24); wall_stop with a 16 px probe half width
	var m := EnemyMinotaur.new()
	m.position = Vector2(330, 320)
	m.facing = 1
	m.hit = h
	m.is_solid = h.point
	m.wall_stop = true
	m.wall_hw = 16.0
	root.add_child(m)
	m.setup("res://assets/enemies/minoHD" if DirAccess.dir_exists_absolute("res://assets/enemies/minoHD") else "res://assets/enemies/mino_hd", JSON.parse_string(FileAccess.get_file_as_string(("res://assets/enemies/minoHD" if DirAccess.dir_exists_absolute("res://assets/enemies/minoHD") else "res://assets/enemies/mino_hd") + "/enemy.json")), target)
	max_x = 0.0
	for i in 1200:
		await physics_frame
		if i % 120 == 0 and "forced_pick" in m: m.forced_pick = EnemyMinotaur.S_THRUST
		max_x = maxf(max_x, m.position.x)
	th.check("minotaur never pushes its body into the wall", max_x <= 400.0 - 16.0 + 0.01, "max x %.1f" % max_x)
	th.finish()
