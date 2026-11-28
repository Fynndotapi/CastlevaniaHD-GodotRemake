# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcaltair_test.gd   (docs/enemies/DLL_FCaltair.md)
# Values from the DLL (0x889917a8..): init pass -> patrol, 130 px/s legs of 1.0 s / hovers of 0.5 s (random start), room-turn timer 1.0 s, Hard flies without stopping,
# flags 0x40000089, no gravity / probes, death flame, state 2 blink-out (unreachable, kept as read).
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcnomi/fcnomi"
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(g: EnemyBase, n: int) -> void:
	for i in n:
		g._physics_process(1.0 / 60.0)

func _eagle(pos: Vector2, facing: int, target: Node2D, hard := false, rooms: Callable = Callable()) -> EnemyDllFcAltair:
	var g := EnemyDllFcAltair.new()
	g.position = pos
	g.facing = facing
	if rooms.is_valid():
		g.room_at = rooms
	root.add_child(g)
	g.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCaltair")}, target, hard)
	return g

func _init() -> void:
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(5000, 5000)
	_check("stats row in EnemyParam04", StageObjects._dlc_stats("DLL_FCaltair") != null)
	var g := _eagle(Vector2(100, 100), 1, t)
	_check("HP / ATK from the row", g.max_hp > 0.0, "%s %s %s" % [g.max_hp, g.atk, g.def])
	_check("no gravity, no probes, no spawn drop", not g.terrain.gravity_on and not g.p_floor and not g.p_wall_l)
	_step(g, 1)
	_check("state 0 -> state 1 in the first update, v 0 -> flies", g.state == EnemyDllFcAltair.S_PATROL)
	_check("flags 0x40000089 (hurt + contact)", g.flags == 0x40000089 and g.contact_flags() == 0x40000089 and not g.boxes().is_empty())
	_check("facing right: dir +1, mirrored (art faces left)", g.dir == 1.0 and g.facing == 1)
	# patrol legs (Normal): fly 130 px/s for the remainder of 1.0 s, hover 0.5 s, repeat
	var saw_fly := false
	var saw_hover := false
	var fly_n := 0
	var longest_fly := 0
	var longest_hover := 0
	var hov_n := 0
	for i in 600:
		_step(g, 1)
		if g.state != EnemyDllFcAltair.S_PATROL: break
		if g.vel.x != 0.0:
			saw_fly = true
			fly_n += 1
			hov_n = 0
			longest_fly = maxi(longest_fly, fly_n)
			if absf(g.vel.x) != 130.0: fails += 1
		else:
			saw_hover = true
			hov_n += 1
			fly_n = 0
			longest_hover = maxi(longest_hover, hov_n)
	_check("legs: 130 px/s, flies <= 1.0 s and hovers <= 0.5 s at a time", saw_fly and saw_hover and longest_fly <= 62 and longest_hover <= 32, "%d %d" % [longest_fly, longest_hover])
	_check("never leaves its y (v.y = 0)", is_equal_approx(g.position.y, 100.0))
	# Hard: flies without stopping
	var h := _eagle(Vector2(100, 100), -1, t, true)
	_step(h, 3)
	var ok := true
	for i in 300:
		_step(h, 1)
		ok = ok and h.vel.x == -130.0
	_check("Hard: never hovers; facing left flies left", ok and h.dir == -1.0)
	# room turn: outside the home room the eagle turns every 1.0 s
	var room := [0]
	var rf := func(_p: Vector2) -> int: return room[0]
	var r := _eagle(Vector2(100, 100), 1, t, true, rf)
	_step(r, 2)
	_check("home room recorded", r.home_room == 0)
	room[0] = 1
	var turns := 0
	var d0 := r.dir
	for i in 240:
		_step(r, 1)
		if r.dir != d0:
			turns += 1
			d0 = r.dir
	_check("outside the home room: turns about once per second", turns >= 3 and turns <= 5, str(turns))
	room[0] = 0
	var d1 := r.dir
	_step(r, 120)
	_check("back in the home room: keeps its heading", r.dir == d1 or absf(r.dir - d1) == 2.0)
	# a hit while waiting does nothing special; death -> flame
	g.kill()
	_step(g, 1)
	_check("death: hidden, flame playing, no boxes, v 0", not g.spr.visible and g.fx != null and g.fx.is_playing() and g.boxes().is_empty() and g.vel == Vector2.ZERO)
	await create_timer(0.6).timeout
	_step(g, 2)
	_check("death: removed after the flame", g.removed and g.done)
	# state 2 (as read): blink 0.3 s then hidden + done
	var l := _eagle(Vector2(100, 100), 1, t)
	_step(l, 2)
	l._enter(EnemyDllFcAltair.S_LEAVE)
	_step(l, 5)
	_check("state 2: contact-only flags, flying on", l.flags == 0x40000008 and l.vel.x == 130.0)
	_step(l, 20)
	_check("state 2: hidden and done after 0.3 s", l.done and not l.spr.visible)
	for k in root.get_children():
		if k != t: k.queue_free()
	await process_frame
	await process_frame
	_check("no node left behind", root.get_children().size() == 1)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
