# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcguillotine_test.gd   (docs/enemies/DLL_FcGuillotine.md)
# Values from the DLL (0x88c91548 param, 0x88c915c0 Load, 0x88c916e8 Init, 0x88c91768 Update): param -> variant (0 / 1 / 2, others 0) and anim speed ((p >> 4) & 0xff) x 0.1;
# anims down 4 / 2 / 0, up 5 / 3 / 1 swapped at the host anim end; percent attack 25 (Hard 50), flags 0x300a1; no gravity, no flip, removed on death.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcgilo/fcgilo"
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(g: EnemyBase, n: int) -> void:
	for i in n:
		g._physics_process(1.0 / 60.0)

func _gil(param: int, hard := false) -> EnemyDllFcGuillotine:
	var g := EnemyDllFcGuillotine.new()
	g.position = Vector2(100, 100)
	g.param = param
	root.add_child(g)
	g.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FcGuillotine")}, null, hard)
	return g

func _init() -> void:
	_check("stats row in EnemyParam04", StageObjects._dlc_stats("DLL_FcGuillotine") != null)
	var g := _gil(0)
	_step(g, 1)
	_check("param 0: variant 0, speed 1.0, down anim 4 first", g.variant == 0 and g.speed == 1.0 and g.anim_name == "a004" and g.state == EnemyDllFcGuillotine.S_DOWN, g.anim_name)
	_check("flags 0x300a1, percent attack 25, no gravity, no flip", g.flags == 0x300a1 and g.contact_flags() == 0x300a1 and g.atk == 25.0 and not g.terrain.gravity_on and g.facing == g.art_dir)
	_check("depth rule not replicated, part shown", g.spr.visible)
	# variant 0: down 5 x 3 = 15 ticks, up (13 + 14 + 15 + 15) = 57 ticks
	var n := 0
	while g.anim_name == "a004" and n < 100:
		_step(g, 1)
		n += 1
	_check("down anim 4 lasts 15 ticks (one already stepped) then the up anim 5", n >= 14 and n <= 16 and g.anim_name == "a005" and g.state == EnemyDllFcGuillotine.S_UP, "%d %s" % [n, g.anim_name])
	n = 0
	while g.anim_name == "a005" and n < 200:
		_step(g, 1)
		n += 1
	_check("up anim 5 lasts 57 ticks then the down anim 4 again", n >= 57 and n <= 59 and g.anim_name == "a004" and g.state == EnemyDllFcGuillotine.S_DOWN, "%d %s" % [n, g.anim_name])
	# box: the 8 px blade edge at the bottom of the current frame
	_step(g, 14)
	var bs := g.boxes()
	_check("box = the blade edge (frame 4: y 40..48 below the point)", bs.size() == 1 and absf(bs[0].position.y - 140.0) < 0.6 and absf(bs[0].size.y - 8.0) < 0.1, str(bs))
	# variant 1 (medium) and 2 (long, param 130 = speed 0.8)
	var m := _gil(1)
	_step(m, 1)
	_check("param 1: variant 1, down anim 2", m.variant == 1 and m.anim_name == "a002")
	var l := _gil(130)
	_step(l, 1)
	_check("param 130: variant 2 (down anim 0), speed 0.8", l.variant == 2 and l.anim_name == "a000" and absf(l.speed - 0.8) < 0.0001, "%s %s" % [l.anim_name, l.speed])
	n = 0
	while l.anim_name == "a000" and n < 200:
		_step(l, 1)
		n += 1
	_check("variant 2 down: 24 ticks / 0.8 = 30 updates, then up anim 1", n >= 29 and n <= 31 and l.anim_name == "a001", "%d" % n)
	var o := _gil(2)
	_check("param 3 / 7: variant 0 (others 0)", _gil(3).variant == 0 and _gil(7).variant == 0 and o.variant == 2)
	var h := _gil(0, true)
	_check("Hard: power 50", h.atk == 50.0 and h.power == 50.0)
	# death: the DLL has no handler: removed at once, nothing drawn
	g.kill()
	_step(g, 2)
	_check("death: removed, hidden, no boxes", g.removed and not g.spr.visible and g.boxes().is_empty())
	for k in root.get_children():
		k.queue_free()
	await process_frame
	await process_frame
	_check("no node left behind", root.get_children().size() == 0)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
